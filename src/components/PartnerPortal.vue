<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { supabase, supabaseConfigured } from '../lib/supabase'

const STATUS_LABELS = { geplant: 'Geplant', durchgefuehrt: 'Durchgeführt', abgesagt: 'Abgesagt' }
const DEADLINE_TEXT = 'Alle Workshops bis spätestens Ende Mai 2027, im Juni 2027 ist der KIWi-Tag.'
const VIEWS = { overview: 'Geplant und durchgeführt', sessions: 'Termine eintragen', reports: 'Kurzberichte', feedback: 'Feedback-Leitfaden' }
// Kurzbericht nach einem gehaltenen Termin (Felder in sessions.report)
const TEXT_ITEMS = [
  { key: 'inhalt', label: 'Was wurde gemacht?' },
  { key: 'gut', label: 'Was hat gut funktioniert?' },
  { key: 'aendern', label: 'Was würden Sie beim nächsten Mal ändern?' },
  { key: 'kinder', label: 'Wie haben die Kinder reagiert?' },
  { key: 'lehrkraft', label: 'Rückmeldung der Lehrkraft' },
]
// Feedback-Leitfaden aus dem KWM-Studienprojekt (FH OÖ, Juni 2026)
const SCHEIBE = [
  'Ich hatte genug Zeit, Dinge auszuprobieren.',
  'Die Erklärungen waren verständlich.',
  'Der Workshop hat Spaß gemacht.',
  'Ich konnte gut mitmachen.',
  'Ich möchte mich weiter mit dem Thema KI beschäftigen.',
  'Ich habe Neues über KI gelernt.',
]
const FINGER = [
  ['Daumen', 'Besonders gut funktioniert hat …'],
  ['Zeigefinger', 'Eine wichtige Erkenntnis war …'],
  ['Mittelfinger', 'Ein Problem oder eine Schwierigkeit war …'],
  ['Ringfinger', 'Für die Zukunft nehme ich mit …'],
  ['Kleiner Finger', 'Zu kurz gekommen ist …'],
]
const TIPPS = [
  ['Zielgruppe', 'An die Lebenswelt anknüpfen (Social Media, Games, Musik, Fake News, Berufe). Medien- und KI-Kompetenz nicht überschätzen, neue Begriffe mit Beispielen erklären. KI als Teil der Lebenswelt zeigen, nicht als Schulstoff, und Geschlechterstereotype vermeiden.'],
  ['KI-Kompetenzen', 'Vier Bereiche: verstehen, nutzen, kritisch reflektieren, gestalten. Einzelne auswählen, nicht alle müssen vorkommen.'],
  ['Datenschutz', 'Keine echten Namen, keine privaten Daten, keine Fotos realer Personen. „Alles, was du eingibst, kann gespeichert werden.“ Tools ohne Account bevorzugen. Nicht alle Kinder haben ein eigenes Handy.'],
  ['Aktivierend arbeiten', 'Ausprobieren lassen, Ergebnisse gemeinsam bewerten, gute und schlechte Prompts vergleichen, Fehler der KI suchen, kleine Gruppen. Keine Leistungsvergleiche und kein Wettbewerb „Mensch gegen KI“.'],
  ['Unterschiede', 'Schnelle Kinder bekommen eine Zusatz-Challenge, unsichere Vorlagen und Beispiele, Kinder mit wenig digitaler Erfahrung mehr Zeit und wenige Toolwechsel. Regelmäßige Pausen.'],
  ['Typische Situationen', '„KI ist besser als Lehrer“: gemeinsam Fehler der KI finden. Unruhe: kurze Aktivphasen. Unsinnige Prompts: Humor zulassen, dann neu fokussieren. Technik streikt: Prompts auf Papier entwickeln.'],
]
const MATERIAL = [
  { file: 'anleitung_feedbackscheibe.pdf', label: 'Anleitung Feedbackscheibe und Feedbackzettel' },
  { file: 'druckvorlage_feedbackscheibe.pdf', label: 'Druckvorlage Feedbackscheibe (A3 und A4)' },
  { file: 'feedbackzettel.pdf', label: 'Feedbackzettel für die Kinder' },
  { file: 'feedbackbox.pdf', label: 'Vorlage Feedback-Box zum Basteln' },
  { file: 'anleitung_fuenf_finger.pdf', label: 'Anleitung Fünf-Finger-Feedback (Ende der Reihe)' },
  { file: 'fuenf_finger_kinder.pdf', label: 'Fünf-Finger-Feedback für die Kinder' },
  { file: 'handout_sek1.pdf', label: 'Handout: Tipps und Tricks zur Workshopgestaltung Sek I' },
]
const materialUrl = (f) => `${import.meta.env.BASE_URL}material/${f}`

const session = ref(null)
const authReady = ref(false)
const username = ref('')
const password = ref('')
const authError = ref('')
const sending = ref(false)

// Gemeinsamer Login: Benutzername ohne @ wird zu <name>@projekt-kiwi.at
const LOGIN_DOMAIN = 'projekt-kiwi.at'
const LEAD = '__lead' // Projektleitung: darf alle Module bearbeiten
const myPartner = ref(localStorage.getItem('kiwi-partner') || '')

const member = ref(null) // { email, partner_id, is_admin }
const partners = ref([])
const schools = ref([])
const modules = ref([])
const plan = ref([])
const sessions = ref([])
const loadError = ref('')
const loadingData = ref(false)

const scope = ref('mine') // 'mine' | 'all' | partner id
const view = ref('overview') // 'overview' | 'sessions' | 'feedback'
const reportModule = ref('all')
const openReportId = ref(null)
const reportDraft = ref(null)
const reportError = ref('')
const reportSaving = ref(false)
const rowErrors = ref({}) // session id -> message
const savingIds = ref(new Set())

let authSub = null

onMounted(async () => {
  if (!supabaseConfigured) {
    authReady.value = true
    return
  }
  const { data } = await supabase.auth.getSession()
  session.value = data.session
  authReady.value = true
  if (session.value) await loadAll()
  const { data: sub } = supabase.auth.onAuthStateChange(async (_event, s) => {
    const was = session.value?.user?.email
    session.value = s
    if (s && s.user?.email !== was) await loadAll()
    if (!s) member.value = null
  })
  authSub = sub.subscription
})

onUnmounted(() => authSub?.unsubscribe())

async function signIn() {
  authError.value = ''
  const name = username.value.trim().toLowerCase()
  if (!name || !password.value) return
  sending.value = true
  const { error } = await supabase.auth.signInWithPassword({
    email: name.includes('@') ? name : `${name}@${LOGIN_DOMAIN}`,
    password: password.value,
  })
  sending.value = false
  if (error) {
    authError.value = /invalid/i.test(error.message) ? 'Benutzername oder Passwort stimmt nicht.' : error.message
    return
  }
  password.value = ''
}

function choosePartner(id) {
  myPartner.value = id
  localStorage.setItem('kiwi-partner', id)
  scope.value = 'mine'
}

async function signOut() {
  await supabase.auth.signOut()
  session.value = null
  member.value = null
}

async function loadAll() {
  loadingData.value = true
  loadError.value = ''
  try {
    const me = session.value.user.email.toLowerCase()
    const { data: m, error: me1 } = await supabase.from('partner_members').select('*').eq('email', me).maybeSingle()
    if (me1) throw me1
    member.value = m
    if (!m) return
    const [p, s, mo, pl, se] = await Promise.all([
      supabase.from('partners').select('*').order('name'),
      supabase.from('schools').select('*').order('name'),
      supabase.from('modules').select('*').order('level').order('name'),
      supabase.from('module_schools').select('*'),
      supabase.from('sessions').select('*').order('date', { nullsFirst: false }),
    ])
    for (const r of [p, s, mo, pl, se]) if (r.error) throw r.error
    partners.value = p.data
    schools.value = s.data
    modules.value = mo.data
    plan.value = pl.data
    sessions.value = se.data.map((x) => ({ ...x, _dirty: false }))
  } catch (e) {
    loadError.value = e.message || String(e)
  } finally {
    loadingData.value = false
  }
}

const partnerName = (id) => partners.value.find((p) => p.id === id)?.name ?? id
const schoolName = (id) => schools.value.find((s) => s.id === id)?.name ?? 'Schule unbekannt'

const myPartnerLabel = computed(() => (myPartner.value === LEAD ? 'Projektleitung' : partnerName(myPartner.value)))

function canEdit(moduleId) {
  if (!member.value || !myPartner.value) return false
  if (myPartner.value === LEAD) return true
  return modules.value.find((m) => m.id === moduleId)?.partner_id === myPartner.value
}

const visibleModules = computed(() => {
  if (!member.value) return []
  if (scope.value === 'all' || (scope.value === 'mine' && myPartner.value === LEAD)) return modules.value
  const pid = scope.value === 'mine' ? myPartner.value : scope.value
  return modules.value.filter((m) => m.partner_id === pid)
})

// Pro Modul: geplante Schulen + Termine, dazu Termine ohne / außerhalb des Plans
function groupsFor(mod) {
  const planned = plan.value.filter((p) => p.module_id === mod.id)
  const plannedIds = new Set(planned.map((p) => p.school_id))
  const modSessions = sessions.value
    .filter((s) => s.module_id === mod.id)
    .sort((a, b) => (a._new ? 1 : 0) - (b._new ? 1 : 0)
      || (a.session_no ?? 99) - (b.session_no ?? 99)
      || String(a.date ?? '9999').localeCompare(String(b.date ?? '9999')))
  const groups = planned
    .map((p) => {
      const rows = modSessions.filter((s) => s.school_id === p.school_id)
      const done = rows.filter((r) => r.status === 'durchgefuehrt').length
      return {
        key: p.school_id,
        school_id: p.school_id,
        title: schoolName(p.school_id),
        classes_planned: p.classes_planned,
        rows,
        done,
        target: mod.sessions_planned,
      }
    })
    .sort((a, b) => a.title.localeCompare(b.title))
  const extra = modSessions.filter((s) => !s.school_id || !plannedIds.has(s.school_id))
  if (extra.length) {
    groups.push({ key: '_extra', school_id: null, title: 'Ohne Schule oder außerhalb des Plans', rows: extra, extra: true })
  }
  return groups
}

const totals = computed(() => {
  const ids = new Set(visibleModules.value.map((m) => m.id))
  const rel = sessions.value.filter((s) => ids.has(s.module_id))
  let target = 0
  for (const m of visibleModules.value) target += plan.value.filter((p) => p.module_id === m.id).length * m.sessions_planned
  return {
    done: rel.filter((s) => s.status === 'durchgefuehrt').length,
    planned: rel.filter((s) => s.status === 'geplant').length,
    undated: rel.filter((s) => s.status === 'geplant' && !s.date).length,
    target,
  }
})

// Erreichte Schüler*innen: dieselbe Klasse kommt zu mehreren Terminen, also pro Schule nur die höchste Zahl.
// Termine ohne Schule werden einzeln gezählt.
function reached(done) {
  const perSchool = new Map()
  let noSchool = 0
  for (const s of done) {
    const n = Number(s.students) || 0
    if (!s.school_id) noSchool += n
    else perSchool.set(s.school_id, Math.max(perSchool.get(s.school_id) || 0, n))
  }
  return noSchool + [...perSchool.values()].reduce((a, b) => a + b, 0)
}

// Übersicht: Soll = geplante Schulen × Termine pro Klasse
const overviewRows = computed(() =>
  modules.value
    .map((m) => {
      const rel = sessions.value.filter((s) => s.module_id === m.id && !s._new)
      const schoolsPlanned = plan.value.filter((p) => p.module_id === m.id).length
      const target = schoolsPlanned * m.sessions_planned
      const done = rel.filter((s) => s.status === 'durchgefuehrt')
      const planned = rel.filter((s) => s.status === 'geplant')
      return {
        id: m.id,
        name: m.name,
        partner_id: m.partner_id,
        level: m.level,
        schoolsPlanned,
        target,
        done: done.length,
        dated: planned.filter((s) => s.date).length,
        undated: planned.filter((s) => !s.date).length,
        open: Math.max(0, target - done.length - planned.length),
        students: reached(done),
        reports: done.filter((s) => hasReport(s.report)).length,
        mine: myPartner.value !== LEAD && m.partner_id === myPartner.value,
      }
    })
    .sort((a, b) => partnerName(a.partner_id).localeCompare(partnerName(b.partner_id)) || a.name.localeCompare(b.name)),
)

const overviewTotals = computed(() => {
  const t = { target: 0, done: 0, dated: 0, undated: 0, open: 0, students: 0, reports: 0 }
  for (const r of overviewRows.value) for (const k of Object.keys(t)) t[k] += r[k]
  return t
})

const pct = (a, b) => (b ? Math.min(100, Math.round((a / b) * 100)) : 0)

// Kurzbericht nach einem gehaltenen Termin
function hasReport(r) {
  return !!r && Object.values(r).some((v) => v !== null && v !== '' && v !== false)
}

function emptyReport() {
  return { ...Object.fromEntries(TEXT_ITEMS.map((i) => [i.key, ''])), feedback_sent: false }
}

function toggleReport(row) {
  reportError.value = ''
  if (openReportId.value === row.id) {
    openReportId.value = null
    return
  }
  reportDraft.value = { ...emptyReport(), ...(row.report || {}) }
  openReportId.value = row.id
}

function cleanReport(d) {
  const out = {}
  for (const i of TEXT_ITEMS) if (d[i.key]?.trim()) out[i.key] = d[i.key].trim()
  if (d.feedback_sent) out.feedback_sent = true
  return Object.keys(out).length ? out : null
}

async function saveReport(row) {
  reportError.value = ''
  reportSaving.value = true
  const { data, error } = await supabase
    .from('sessions')
    .update({ report: cleanReport(reportDraft.value), updated_by: myPartnerLabel.value })
    .eq('id', row.id)
    .select()
    .single()
  reportSaving.value = false
  if (error) {
    reportError.value = error.message
    return
  }
  const i = sessions.value.findIndex((x) => x.id === row.id)
  sessions.value.splice(i, 1, { ...data, _dirty: row._dirty })
  openReportId.value = null
}

// Feedback-Seite: alle Kurzberichte, neueste zuerst
const reportCards = computed(() =>
  sessions.value
    .filter((s) => hasReport(s.report) && (reportModule.value === 'all' || s.module_id === reportModule.value))
    .map((s) => {
      const m = modules.value.find((x) => x.id === s.module_id)
      return { ...s, moduleName: m?.name, partner: partnerName(m?.partner_id) }
    })
    .sort((a, b) => String(b.date ?? '').localeCompare(String(a.date ?? ''))),
)

const fmtDate = (d) => (d ? d.split('-').reverse().join('.') : 'ohne Datum')

function addSession(mod, group) {
  const nextNo = Math.max(0, ...group.rows.map((r) => r.session_no || 0)) + 1
  sessions.value.push({
    id: `new-${crypto.randomUUID()}`,
    module_id: mod.id,
    school_id: group.school_id,
    session_no: nextNo <= mod.sessions_planned ? nextNo : null,
    date: null,
    classes: group.classes_planned ?? 1,
    students: null,
    status: 'geplant',
    notes: '',
    _dirty: true,
    _new: true,
  })
}

function markDirty(row) {
  row._dirty = true
}

function toPayload(row) {
  const num = (v) => (v === '' || v === null || v === undefined ? null : Number(v))
  return {
    module_id: row.module_id,
    school_id: row.school_id || null,
    session_no: num(row.session_no),
    date: row.date || null,
    classes: num(row.classes),
    students: num(row.students),
    status: row.status,
    notes: row.notes?.trim() || null,
    updated_by: myPartnerLabel.value,
  }
}

async function saveRow(row) {
  rowErrors.value = { ...rowErrors.value, [row.id]: '' }
  savingIds.value = new Set(savingIds.value).add(row.id)
  const payload = toPayload(row)
  const q = row._new
    ? supabase.from('sessions').insert(payload).select().single()
    : supabase.from('sessions').update(payload).eq('id', row.id).select().single()
  const { data, error } = await q
  const s = new Set(savingIds.value)
  s.delete(row.id)
  savingIds.value = s
  if (error) {
    rowErrors.value = { ...rowErrors.value, [row.id]: error.message }
    return
  }
  const i = sessions.value.findIndex((x) => x.id === row.id)
  sessions.value.splice(i, 1, { ...data, _dirty: false })
}

async function deleteRow(row) {
  if (!row._new) {
    const { error } = await supabase.from('sessions').delete().eq('id', row.id)
    if (error) {
      rowErrors.value = { ...rowErrors.value, [row.id]: error.message }
      return
    }
  }
  sessions.value = sessions.value.filter((x) => x.id !== row.id)
}

function exportCsv() {
  const head = ['Modul', 'Partner', 'Schule', 'Termin', 'Datum', 'Klassen', 'SuS', 'Status', 'Notiz', 'Geändert von', 'Geändert am']
  const ids = new Set(visibleModules.value.map((m) => m.id))
  const lines = sessions.value
    .filter((s) => ids.has(s.module_id) && !s._new)
    .map((s) => {
      const m = modules.value.find((x) => x.id === s.module_id)
      return [m?.name, partnerName(m?.partner_id), s.school_id ? schoolName(s.school_id) : '', s.session_no ?? '', s.date ?? '',
        s.classes ?? '', s.students ?? '', STATUS_LABELS[s.status], s.notes ?? '', s.updated_by ?? '', s.updated_at ?? '']
    })
  const csv = [head, ...lines].map((r) => r.map((v) => `"${String(v ?? '').replace(/"/g, '""')}"`).join(';')).join('\n')
  const a = document.createElement('a')
  a.href = URL.createObjectURL(new Blob(['﻿' + csv], { type: 'text/csv;charset=utf-8' }))
  a.download = `kiwi_termine_${new Date().toISOString().slice(0, 10)}.csv`
  a.click()
  URL.revokeObjectURL(a.href)
}
</script>

<template>
  <section class="portal">
    <div v-if="!supabaseConfigured" class="portal-note">
      Das Partner-Portal ist noch nicht verbunden. Es fehlen <code>VITE_SUPABASE_URL</code> und
      <code>VITE_SUPABASE_PUBLISHABLE_KEY</code> (siehe <code>.env.example</code>).
    </div>

    <div v-else-if="!authReady" class="portal-note">Anmeldung wird geprüft …</div>

    <!-- Login -->
    <div v-else-if="!session" class="portal-login">
      <h2>Anmeldung für Konsortialpartner</h2>
      <p>
        Hier tragen die Partner ein, welche Workshops sie an welcher Schule gehalten haben, und planen die
        nächsten Termine. Benutzername und Passwort sind für alle Partner gleich.
      </p>
      <form class="login-form" @submit.prevent="signIn">
        <div class="login-grid">
          <label for="portal-user">Benutzername</label>
          <input id="portal-user" v-model="username" type="text" required autocomplete="username" autocapitalize="none" />
          <label for="portal-pw">Passwort</label>
          <input id="portal-pw" v-model="password" type="password" required autocomplete="current-password" />
        </div>
        <button class="btn" type="submit" :disabled="sending">{{ sending ? 'Wird geprüft …' : 'Anmelden' }}</button>
        <p v-if="authError" class="portal-error">{{ authError }}</p>
      </form>
    </div>

    <!-- Eingeloggt -->
    <template v-else>
      <div class="portal-bar">
        <span v-if="myPartner">
          Sie tragen ein für <strong>{{ myPartnerLabel }}</strong>
          <button class="btn-link change-link" type="button" @click="myPartner = ''">ändern</button>
        </span>
        <span v-else></span>
        <button class="btn-link" type="button" @click="signOut">Abmelden</button>
      </div>

      <div v-if="loadingData" class="portal-note">Daten werden geladen …</div>
      <div v-else-if="loadError" class="portal-error">Fehler: {{ loadError }}</div>
      <div v-else-if="!member" class="portal-error">
        Dieser Zugang ist nicht freigeschaltet. Bitte bei der KIWi-Projektleitung melden.
      </div>

      <div v-else-if="!myPartner" class="portal-login">
        <h2>Für welche Organisation tragen Sie ein?</h2>
        <p>Sie können dann die Termine der Module Ihrer Organisation bearbeiten. Alle anderen sehen Sie zum Lesen.</p>
        <div class="partner-pick">
          <button v-for="p in partners" :key="p.id" class="btn" type="button" @click="choosePartner(p.id)">{{ p.name }}</button>
          <button class="btn secondary" type="button" @click="choosePartner(LEAD)">Projektleitung (alle Module)</button>
        </div>
      </div>

      <template v-else>
        <p class="portal-deadline">{{ DEADLINE_TEXT }}</p>

        <nav class="portal-tabs" role="tablist">
          <button
            v-for="(label, key) in VIEWS"
            :key="key"
            type="button"
            role="tab"
            class="portal-tab"
            :class="{ active: view === key }"
            :aria-selected="view === key"
            @click="view = key"
          >
            {{ label }}
          </button>
        </nav>

        <!-- Übersicht: geplant und durchgeführt -->
        <section v-if="view === 'overview'" class="overview">
          <div class="overview-sum">
            <div><strong>{{ overviewTotals.done }}</strong> von {{ overviewTotals.target }} geplanten Terminen durchgeführt</div>
            <div class="bar"><span :style="{ width: pct(overviewTotals.done, overviewTotals.target) + '%' }"></span></div>
            <div class="overview-sub">
              {{ overviewTotals.dated }} mit Datum geplant · {{ overviewTotals.undated }} geplant ohne Datum ·
              {{ overviewTotals.open }} noch gar nicht eingetragen · {{ overviewTotals.students }} Schüler*innen erreicht ·
              {{ overviewTotals.reports }} von {{ overviewTotals.done }} Kurzberichten da
            </div>
          </div>
          <div class="table-wrap">
            <table class="overview-table">
              <thead>
                <tr>
                  <th>Modul</th><th>Träger</th><th>Stufe</th><th class="r">Soll</th><th>Durchgeführt</th>
                  <th class="r" title="geplant, Datum steht">Mit Datum</th><th class="r" title="geplant, Datum fehlt">Ohne Datum</th><th class="r" title="noch gar nicht eingetragen">Offen</th><th class="r">SuS</th><th class="r" title="Kurzberichte zu durchgeführten Terminen">Berichte</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="r in overviewRows" :key="r.id" :class="{ mine: r.mine }">
                  <td>{{ r.name }}</td>
                  <td>{{ partnerName(r.partner_id) }}</td>
                  <td>{{ r.level }}</td>
                  <td class="r">{{ r.target }}</td>
                  <td>
                    <div class="cell-bar">
                      <span class="cell-num">{{ r.done }}</span>
                      <div class="bar small" :class="{ complete: r.target && r.done >= r.target }"><span :style="{ width: pct(r.done, r.target) + '%' }"></span></div>
                    </div>
                  </td>
                  <td class="r">{{ r.dated || '–' }}</td>
                  <td class="r" :class="{ warn: r.undated }">{{ r.undated || '–' }}</td>
                  <td class="r" :class="{ warn: r.open }">{{ r.open || '–' }}</td>
                  <td class="r">{{ r.students || '–' }}</td>
                  <td class="r" :class="{ warn: r.reports < r.done }">{{ r.done ? `${r.reports}/${r.done}` : '–' }}</td>
                </tr>
              </tbody>
            </table>
          </div>
          <p class="hint">
            Soll = geplante Schulen × Termine pro Klasse laut Planung. Offen = Termine, die noch gar nicht eingetragen sind.
            SuS: pro Schule die höchste eingetragene Zahl, weil dieselbe Klasse zu mehreren Terminen kommt.
            <template v-if="myPartner !== LEAD">Ihre Module sind hervorgehoben.</template>
          </p>
        </section>

        <!-- Kurzberichte -->
        <section v-else-if="view === 'reports'" class="feedback">
          <p class="hint">
            Nach jedem gehaltenen Termin unter „Termine eintragen“ beim Termin auf <strong>Kurzbericht</strong> klicken und ein paar Sätze eintragen.
            Hier sehen alle Partner die Berichte, auch die der anderen Module.
          </p>
          <div class="portal-controls">
            <label>
              Modul:
              <select v-model="reportModule">
                <option value="all">Alle Module</option>
                <option v-for="m in modules" :key="m.id" :value="m.id">{{ m.name }}</option>
              </select>
            </label>
            <span class="portal-totals">{{ reportCards.length }} {{ reportCards.length === 1 ? 'Kurzbericht' : 'Kurzberichte' }}</span>
          </div>
          <p v-if="!reportCards.length" class="empty">Für diese Auswahl gibt es noch keinen Kurzbericht.</p>
          <article v-for="c in reportCards" :key="c.id" class="report-card">
            <header>
              <strong>{{ c.moduleName }}</strong>
              <span class="module-meta">
                {{ c.partner }} · {{ c.school_id ? schoolName(c.school_id) : 'Schule offen' }} · {{ fmtDate(c.date) }}
                <template v-if="c.students"> · {{ c.students }} SuS</template>
                <template v-if="c.report.feedback_sent"> · Feedback-Unterlagen abgegeben</template>
              </span>
            </header>
            <dl>
              <template v-for="i in TEXT_ITEMS" :key="i.key">
                <template v-if="c.report[i.key]">
                  <dt>{{ i.label }}</dt>
                  <dd>{{ c.report[i.key] }}</dd>
                </template>
              </template>
            </dl>
          </article>
        </section>

        <!-- Feedback-Leitfaden (KWM-Studienprojekt) -->
        <section v-else-if="view === 'feedback'" class="feedback guide">
          <div class="fb-box">
            <h3>Feedback-Leitfaden für Workshopleitende</h3>
            <p>
              Erarbeitet von Studierenden des Masterstudiengangs Kommunikation, Wissen, Medien (KWM) der FH OÖ im KIWi-Studienprojekt,
              Stand Juni 2026. Schwerpunkt Sekundarstufe I, die Methoden passen aber für alle Stufen.
              Feedback gibt es auf zwei Ebenen: nach jedem Workshop und einmal am Ende der ganzen Reihe.
            </p>
          </div>

          <div class="fb-box">
            <h3>1. Nach jedem Workshop: Feedbackscheibe und Feedbackzettel</h3>
            <p>
              Die Scheibe hat sechs Aussagen und drei Ringe. Jedes Kind klebt pro Aussage einen Punkt:
              innen heißt „passt nicht“, die Mitte „teils“, außen „passt gut“. Statt Klebepunkten gehen auch gemalte Punkte.
            </p>
            <ul>
              <li v-for="s in SCHEIBE" :key="s">{{ s }}</li>
            </ul>
            <p>
              Dazu schreibt jedes Kind anonym einen Feedbackzettel und wirft ihn in die Feedback-Box:
              „Was habe ich heute über KI gelernt?“ und „Was möchte ich noch über KI lernen?“.
              Danach bespricht die Gruppe das Ergebnis, die Workshopleitung moderiert.
            </p>
            <p><strong>Material:</strong> Plakat mit der Scheibe, sechs Klebepunkte pro Kind, Feedbackzettel, Feedback-Box, Stifte.
              Eine fertige Box kann bei der Projektleitung ausgeliehen werden.</p>
            <p><strong>Danach an die Projektleitung:</strong> ein gut lesbares Foto der bepunkteten Scheibe (mit Datum, Schule und Klasse),
              die Zettel aus der Box und kurze Notizen zu wichtigen mündlichen Anmerkungen.</p>
          </div>

          <div class="fb-box">
            <h3>2. Am Ende der Reihe: Fünf-Finger-Feedback</h3>
            <p>Nur im letzten Workshop der Reihe, etwa 20 Minuten. Jedes Kind bekommt zwei Blätter: die beschriftete Hand als Anleitung und eine leere Hand zum Ausfüllen.</p>
            <ul>
              <li v-for="f in FINGER" :key="f[0]"><strong>{{ f[0] }}:</strong> {{ f[1] }}</li>
            </ul>
            <p><strong>Danach an die Projektleitung:</strong> alle ausgefüllten Blätter, mit Schule und Klasse beschriftet.</p>
          </div>

          <div class="fb-box">
            <h3>3. Tipps zur Workshopgestaltung</h3>
            <dl>
              <template v-for="tip in TIPPS" :key="tip[0]">
                <dt>{{ tip[0] }}</dt>
                <dd>{{ tip[1] }}</dd>
              </template>
            </dl>
          </div>

          <div class="fb-box">
            <h3>Unterlagen zum Ausdrucken</h3>
            <ul class="material">
              <li v-for="m in MATERIAL" :key="m.file"><a :href="materialUrl(m.file)" target="_blank" rel="noopener">{{ m.label }}</a></li>
            </ul>
          </div>
        </section>

        <template v-else>
        <div class="portal-controls">
          <label>
            Anzeigen:
            <select v-model="scope">
              <option value="mine">Meine Module ({{ myPartnerLabel }})</option>
              <option value="all">Alle Module</option>
              <option v-for="p in partners" :key="p.id" :value="p.id">{{ p.name }}</option>
            </select>
          </label>
          <span class="portal-totals">
            {{ totals.done }} von {{ totals.target }} geplanten Terminen durchgeführt · {{ totals.planned }} geplant<template v-if="totals.undated">, davon {{ totals.undated }} ohne Datum</template>
          </span>
          <button class="btn-link" type="button" @click="exportCsv">CSV exportieren</button>
        </div>

        <p v-if="!visibleModules.length" class="portal-note">Für diese Auswahl sind keine Module hinterlegt.</p>

        <article v-for="mod in visibleModules" :key="mod.id" class="module-card">
          <header class="module-head">
            <h3>{{ mod.name }}</h3>
            <span class="module-meta">
              {{ partnerName(mod.partner_id) }} · {{ mod.level }} · {{ mod.sessions_planned }}
              {{ mod.sessions_planned === 1 ? 'Termin' : 'Termine' }} à {{ mod.hours_per_session }} h pro Klasse
              <span v-if="!canEdit(mod.id)" class="readonly-tag">nur lesen</span>
            </span>
          </header>

          <div v-for="g in groupsFor(mod)" :key="g.key" class="school-group" :class="{ extra: g.extra }">
            <div class="school-head">
              <strong>{{ g.title }}</strong>
              <span v-if="!g.extra" class="progress" :class="{ complete: g.done >= g.target }">
                {{ g.done }}/{{ g.target }} durchgeführt · {{ g.classes_planned }} {{ g.classes_planned === 1 ? 'Klasse' : 'Klassen' }} geplant
              </span>
            </div>

            <table v-if="g.rows.length" class="session-table">
              <thead>
                <tr>
                  <th>Termin</th><th>Datum</th><th>Klassen</th><th>SuS</th><th>Status</th><th>Notiz</th><th></th>
                </tr>
              </thead>
              <tbody>
                <template v-for="row in g.rows" :key="row.id">
                <tr :class="{ dirty: row._dirty }">
                  <template v-if="canEdit(mod.id)">
                    <td><input v-model="row.session_no" type="number" min="1" class="num" @input="markDirty(row)" /></td>
                    <td><input v-model="row.date" type="date" @input="markDirty(row)" /></td>
                    <td><input v-model="row.classes" type="number" min="0" class="num" @input="markDirty(row)" /></td>
                    <td><input v-model="row.students" type="number" min="0" class="num" @input="markDirty(row)" /></td>
                    <td>
                      <select v-model="row.status" @change="markDirty(row)">
                        <option v-for="(label, key) in STATUS_LABELS" :key="key" :value="key">{{ label }}</option>
                      </select>
                    </td>
                    <td>
                      <select v-if="g.extra" v-model="row.school_id" class="school-select" @change="markDirty(row)">
                        <option :value="null">Schule wählen …</option>
                        <option v-for="s in schools" :key="s.id" :value="s.id">{{ s.name }}</option>
                      </select>
                      <input v-model="row.notes" type="text" @input="markDirty(row)" />
                    </td>
                    <td class="actions">
                      <button v-if="row._dirty" class="btn small" type="button" :disabled="savingIds.has(row.id)" @click="saveRow(row)">Speichern</button>
                      <button
                        v-if="row.status === 'durchgefuehrt' && !row._new"
                        class="btn-link report-link"
                        :class="{ has: hasReport(row.report) }"
                        type="button"
                        @click="toggleReport(row)"
                      >
                        {{ hasReport(row.report) ? 'Kurzbericht ✓' : 'Kurzbericht' }}
                      </button>
                      <button class="btn-link danger" type="button" @click="deleteRow(row)">Löschen</button>
                      <div v-if="rowErrors[row.id]" class="portal-error small">{{ rowErrors[row.id] }}</div>
                    </td>
                  </template>
                  <template v-else>
                    <td>{{ row.session_no ?? '–' }}</td>
                    <td>{{ row.date ?? 'offen' }}</td>
                    <td>{{ row.classes ?? '–' }}</td>
                    <td>{{ row.students ?? '–' }}</td>
                    <td><span class="status" :class="row.status">{{ STATUS_LABELS[row.status] }}</span></td>
                    <td>{{ row.notes }}</td>
                    <td>
                      <button v-if="hasReport(row.report)" class="btn-link report-link has" type="button" @click="toggleReport(row)">Kurzbericht</button>
                    </td>
                  </template>
                </tr>
                <tr v-if="openReportId === row.id" class="report-row">
                  <td colspan="7">
                    <form v-if="canEdit(mod.id)" class="report-form" @submit.prevent="saveReport(row)">
                      <h4>Kurzbericht: {{ mod.name }}, {{ g.title }}, {{ fmtDate(row.date) }}</h4>
                      <label v-for="i in TEXT_ITEMS" :key="i.key" class="text-item">{{ i.label }}
                        <textarea v-model="reportDraft[i.key]" rows="2"></textarea>
                      </label>
                      <label class="check-item">
                        <input v-model="reportDraft.feedback_sent" type="checkbox" />
                        Feedback-Unterlagen (Foto der Scheibe, Zettel) an die Projektleitung geschickt
                      </label>
                      <div class="actions">
                        <button class="btn small" type="submit" :disabled="reportSaving">{{ reportSaving ? 'Wird gespeichert …' : 'Kurzbericht speichern' }}</button>
                        <button class="btn-link" type="button" @click="openReportId = null">Schließen</button>
                        <span v-if="reportError" class="portal-error small">{{ reportError }}</span>
                      </div>
                    </form>
                    <div v-else class="report-form">
                      <dl>
                        <template v-for="i in TEXT_ITEMS" :key="i.key">
                          <template v-if="row.report?.[i.key]"><dt>{{ i.label }}</dt><dd>{{ row.report[i.key] }}</dd></template>
                        </template>
                      </dl>
                    </div>
                  </td>
                </tr>
                </template>
              </tbody>
            </table>
            <p v-else class="empty">Noch kein Termin eingetragen.</p>

            <button v-if="canEdit(mod.id) && !g.extra" class="btn-link" type="button" @click="addSession(mod, g)">+ Termin hinzufügen</button>
          </div>
        </article>
        </template>
      </template>
    </template>
  </section>
</template>

<style scoped>
.portal { display: flex; flex-direction: column; gap: 1rem; }
.portal-note { padding: 1rem; background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; color: #5c5c5c; }
.portal-error { color: #991b1b; }
.portal-error.small { font-size: 0.8rem; margin-top: 0.25rem; }
.portal-ok { color: #2d6a4f; }
.portal-login { background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; padding: 1.5rem; }
.portal-login h2 { margin: 0 0 0.5rem; font-size: 1.2rem; }
.login-form label { display: block; font-size: 0.85rem; color: #5c5c5c; margin-bottom: 0.25rem; }
.login-row { display: flex; gap: 0.5rem; flex-wrap: wrap; }
.login-row input { flex: 1 1 16rem; padding: 0.5rem 0.75rem; font: inherit; border: 1px solid #d6d2cb; border-radius: 0.375rem; }
.login-row .btn { margin-top: 0; }
.login-grid { display: grid; grid-template-columns: max-content minmax(0, 18rem); gap: 0.5rem 0.75rem; align-items: center; margin-bottom: 0.75rem; }
.login-grid label { margin: 0; }
.login-grid input { padding: 0.5rem 0.75rem; font: inherit; border: 1px solid #d6d2cb; border-radius: 0.375rem; }
.partner-pick { display: flex; flex-wrap: wrap; gap: 0.5rem; }
.partner-pick .btn { margin: 0; }
.btn.secondary { background: #fff; color: #2d6a4f; border: 1px solid #2d6a4f; }
.portal-ok p { margin: 0 0 0.5rem; }
.portal-ok .hint { color: #5c5c5c; font-size: 0.85rem; }
.portal-bar { display: flex; justify-content: space-between; align-items: center; font-size: 0.9rem; color: #5c5c5c; }
.portal-deadline { margin: 0; padding: 0.6rem 0.9rem; background: #fff8e6; border: 1px solid #f0dca8; border-radius: 0.375rem; font-size: 0.9rem; }
.portal-controls { display: flex; gap: 1rem; align-items: center; flex-wrap: wrap; font-size: 0.9rem; }
.portal-controls select { font: inherit; padding: 0.3rem 0.5rem; margin-left: 0.25rem; }
.portal-totals { color: #5c5c5c; flex: 1; }
.btn-link { background: none; border: none; color: #2d6a4f; font: inherit; font-size: 0.85rem; cursor: pointer; padding: 0.25rem 0; }
.btn-link:hover { text-decoration: underline; }
.btn-link.danger { color: #991b1b; }
.change-link { margin-left: 0.5rem; }
.btn.small { margin: 0; padding: 0.25rem 0.6rem; font-size: 0.8rem; }
.btn:disabled { opacity: 0.6; cursor: default; }
.module-card { background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; padding: 1rem 1.25rem; }
.module-head h3 { margin: 0; font-size: 1.05rem; }
.module-meta { font-size: 0.82rem; color: #5c5c5c; }
.readonly-tag { margin-left: 0.5rem; padding: 0.05rem 0.4rem; border-radius: 0.25rem; background: #eee; font-size: 0.75rem; }
.school-group { margin-top: 0.9rem; padding-top: 0.75rem; border-top: 1px solid #f0ede8; }
.school-group.extra { background: #fdf6f0; margin-left: -0.5rem; margin-right: -0.5rem; padding: 0.75rem 0.5rem 0.5rem; border-radius: 0.375rem; }
.school-head { display: flex; justify-content: space-between; gap: 0.5rem; flex-wrap: wrap; font-size: 0.92rem; }
.progress { font-size: 0.8rem; color: #8a5a00; }
.progress.complete { color: #2d6a4f; }
.session-table { width: 100%; border-collapse: collapse; margin-top: 0.5rem; font-size: 0.85rem; }
.session-table th { text-align: left; font-weight: 500; color: #5c5c5c; padding: 0.25rem 0.3rem; border-bottom: 1px solid #e0ddd8; }
.session-table td { padding: 0.3rem; vertical-align: top; }
.session-table tr.dirty { background: #fffbea; }
.session-table input, .session-table select { font: inherit; font-size: 0.85rem; padding: 0.2rem 0.3rem; border: 1px solid #d6d2cb; border-radius: 0.25rem; width: 100%; }
.session-table input.num { width: 3.5rem; }
.session-table input[type='date'] { width: 9rem; }
.school-select { margin-bottom: 0.25rem; }
.actions { white-space: nowrap; display: flex; gap: 0.5rem; align-items: center; flex-wrap: wrap; }
.status { padding: 0.05rem 0.4rem; border-radius: 0.25rem; font-size: 0.78rem; }
.status.durchgefuehrt { background: #e3f1ea; color: #1b4332; }
.status.geplant { background: #fff1d6; color: #8a5a00; }
.status.abgesagt { background: #f3e1e1; color: #991b1b; }
.empty { margin: 0.4rem 0; font-size: 0.85rem; color: #8a8a8a; }
.portal-tabs { display: flex; gap: 0.25rem; border-bottom: 1px solid #e0ddd8; flex-wrap: wrap; }
.portal-tab { background: none; border: none; border-bottom: 2px solid transparent; padding: 0.5rem 0.9rem; font: inherit; font-size: 0.92rem; color: #5c5c5c; cursor: pointer; margin-bottom: -1px; }
.portal-tab.active { color: #2d6a4f; border-bottom-color: #2d6a4f; font-weight: 600; }
.overview, .feedback { display: flex; flex-direction: column; gap: 0.9rem; }
.overview-sum { background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; padding: 1rem 1.25rem; display: flex; flex-direction: column; gap: 0.5rem; }
.overview-sub { font-size: 0.85rem; color: #5c5c5c; }
.bar { height: 0.6rem; background: #f0ede8; border-radius: 999px; overflow: hidden; }
.bar span { display: block; height: 100%; background: #2d6a4f; }
.bar.small { height: 0.4rem; flex: 1; min-width: 2.5rem; }
.bar.small span { background: #c99a2e; }
.bar.small.complete span { background: #2d6a4f; }
.cell-bar { display: flex; align-items: center; gap: 0.5rem; }
.cell-num { min-width: 1.2rem; text-align: right; }
.table-wrap { overflow-x: auto; background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; }
.overview-table { width: 100%; border-collapse: collapse; font-size: 0.85rem; }
.overview-table th { text-align: left; font-weight: 500; color: #5c5c5c; padding: 0.5rem 0.5rem; border-bottom: 1px solid #e0ddd8; white-space: nowrap; }
.overview-table td { padding: 0.45rem 0.5rem; border-bottom: 1px solid #f4f2ee; }
.overview-table .r { text-align: right; }
.overview-table td.warn { color: #8a5a00; font-weight: 600; }
.overview-table tr.mine td { background: #f0f7f3; }
.overview-table tr.mine td:first-child { font-weight: 600; }
.hint { font-size: 0.8rem; color: #6b6b6b; margin: 0; }
.fb-box { background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; padding: 1rem 1.25rem; }
.fb-box h3, .fb-title { margin: 0 0 0.5rem; font-size: 1rem; }
.fb-box h4 { margin: 0.9rem 0 0.35rem; font-size: 0.9rem; }
.fb-box ol { margin: 0 0 0.6rem; padding-left: 1.2rem; font-size: 0.9rem; display: flex; flex-direction: column; gap: 0.3rem; }
.material { margin: 0; padding-left: 1.2rem; font-size: 0.88rem; columns: 2 18rem; }
.material a { color: #2d6a4f; }
.report-card { background: #fff; border: 1px solid #e0ddd8; border-radius: 0.5rem; padding: 0.9rem 1.25rem; display: flex; flex-direction: column; gap: 0.5rem; }
.report-card header { display: flex; flex-direction: column; gap: 0.15rem; }
dl { margin: 0; font-size: 0.87rem; }
dt { color: #5c5c5c; font-size: 0.8rem; margin-top: 0.4rem; }
dd { margin: 0.1rem 0 0; white-space: pre-wrap; }
.report-link.has { color: #1b4332; font-weight: 600; }
.report-row td { background: #f8f7f4; padding: 0.75rem; }
.report-form { display: flex; flex-direction: column; gap: 0.6rem; }
.report-form h4 { margin: 0; font-size: 0.92rem; }
.text-item { display: flex; flex-direction: column; gap: 0.2rem; font-size: 0.82rem; color: #5c5c5c; }
.report-form textarea { font: inherit; font-size: 0.87rem; padding: 0.35rem 0.5rem; border: 1px solid #d6d2cb; border-radius: 0.25rem; resize: vertical; }
.check-item { display: flex; gap: 0.5rem; align-items: center; font-size: 0.85rem; justify-content: flex-start; }
.session-table .check-item input { width: auto; flex: none; margin: 0; }
.guide p { margin: 0 0 0.5rem; font-size: 0.9rem; }
.guide ul { margin: 0 0 0.6rem; padding-left: 1.2rem; font-size: 0.9rem; }
.report-form .actions { display: flex; gap: 0.75rem; align-items: center; }
@media (max-width: 640px) {
  .session-table thead { display: none; }
  .session-table tr { display: grid; grid-template-columns: repeat(2, 1fr); gap: 0.25rem; padding: 0.4rem 0; border-bottom: 1px solid #f0ede8; }
}
</style>
