<script setup>
import { ref, computed, onMounted } from 'vue'
import { useKiwiDb } from './composables/useKiwiDb'
import PartnerPortal from './components/PartnerPortal.vue'

const {
  loading,
  error,
  load,
  schools,
  persons,
  hostingOrgs,
  workshops,
  schoolContacts,
  schoolWorkshops,
} = useKiwiDb()

// Magic-Link-Rückkehr (#partner, Token im Hash oder ?code=) öffnet direkt das Partner-Portal
const openPartnerTab = /partner|access_token|error_description/.test(window.location.hash) || /[?&]code=/.test(window.location.search)
const activeTab = ref(openPartnerTab ? 'partner' : 'organisation') // 'organisation' | 'schools' | 'workshops' | 'partner'

const expandedSchoolGroupName = ref(null) // Schule tab: expand by school name (groups Sek I + Sek II)
const expandedWorkshopId = ref(null)
const expandedWorkshopInListId = ref(null) // for "by workshop" tab
const expandedSchoolInOrgKey = ref(null) // Organisation tab: "workshopId-schoolName" when school group expanded

// Group schools by name so Sek I and Sek II appear as one entry
const groupedSchools = computed(() => {
  const byName = new Map()
  for (const s of schools.value) {
    if (!byName.has(s.name)) {
      byName.set(s.name, { name: s.name, ids: [], schoolTypes: [] })
    }
    const g = byName.get(s.name)
    g.ids.push(s.id)
    g.schoolTypes.push(s.school_type)
  }
  return [...byName.values()].sort((a, b) => a.name.localeCompare(b.name))
})

function contactsForSchool(schoolId) {
  const personIds = schoolContacts.value
    .filter((sc) => sc.school_id === schoolId)
    .map((sc) => sc.person_id)
  return persons.value.filter((p) => personIds.includes(p.id))
}

function contactsForSchoolGroup(schoolIds) {
  const seen = new Set()
  const out = []
  for (const id of schoolIds) {
    for (const c of contactsForSchool(id)) {
      if (!seen.has(c.id)) {
        seen.add(c.id)
        out.push(c)
      }
    }
  }
  return out.sort((a, b) => a.name.localeCompare(b.name))
}

function workshopsForSchool(schoolId) {
  const workshopIds = schoolWorkshops.value
    .filter((sw) => sw.school_id === schoolId)
    .map((sw) => sw.workshop_id)
  return workshops.value.filter((w) => workshopIds.includes(w.id))
}

function workshopsForSchoolGroup(schoolIds) {
  const seen = new Set()
  const out = []
  for (const id of schoolIds) {
    for (const w of workshopsForSchool(id)) {
      if (!seen.has(w.id)) {
        seen.add(w.id)
        out.push(w)
      }
    }
  }
  return out.sort((a, b) => (a.host_name || '').localeCompare(b.host_name || '') || a.name.localeCompare(b.name))
}

function schoolsForWorkshop(workshopId) {
  const schoolIds = schoolWorkshops.value
    .filter((sw) => sw.workshop_id === workshopId)
    .map((sw) => sw.school_id)
  return schools.value.filter((s) => schoolIds.includes(s.id))
}

// Same schools as schoolsForWorkshop but grouped by school name (Sek I + Sek II together)
function schoolsForWorkshopGrouped(workshopId) {
  const flat = schoolsForWorkshop(workshopId)
  const byName = new Map()
  for (const s of flat) {
    if (!byName.has(s.name)) {
      byName.set(s.name, { name: s.name, ids: [], schoolTypes: [] })
    }
    const g = byName.get(s.name)
    g.ids.push(s.id)
    g.schoolTypes.push(s.school_type)
  }
  return [...byName.values()].sort((a, b) => a.name.localeCompare(b.name))
}

function workshopsForOrg(orgId) {
  return workshops.value.filter((w) => w.hosting_organisation_id === orgId)
}

function toggleSchoolGroupExpand(groupName) {
  expandedSchoolGroupName.value = expandedSchoolGroupName.value === groupName ? null : groupName
}

function toggleWorkshopExpand(id) {
  expandedWorkshopId.value = expandedWorkshopId.value === id ? null : id
}

function toggleWorkshopInListExpand(id) {
  expandedWorkshopInListId.value = expandedWorkshopInListId.value === id ? null : id
}

function schoolInOrgExpandKey(workshopId, schoolName) {
  return `${workshopId}-${schoolName}`
}
function toggleSchoolInOrgExpand(workshopId, schoolName) {
  const key = schoolInOrgExpandKey(workshopId, schoolName)
  expandedSchoolInOrgKey.value = expandedSchoolInOrgKey.value === key ? null : key
}

onMounted(load)
</script>

<template>
  <div class="app">
    <header class="header">
      <h1>KIWi Consortium – Datenbank</h1>
      <p class="subtitle">Schulen, Ansprechpersonen & Workshops</p>
    </header>

    <div v-if="loading" class="loading">
      <div class="spinner" aria-hidden="true"></div>
      <p>Datenbank wird geladen …</p>
    </div>

    <div v-else-if="error" class="error">
      <p><strong>Fehler:</strong> {{ error }}</p>
      <button type="button" class="btn" @click="load">Erneut laden</button>
    </div>

    <template v-else>
      <nav class="tabs" role="tablist" aria-label="Ansicht">
        <button
          type="button"
          role="tab"
          class="tab"
          :class="{ active: activeTab === 'organisation' }"
          :aria-selected="activeTab === 'organisation'"
          @click="activeTab = 'organisation'"
        >
          Organisation
        </button>
        <button
          type="button"
          role="tab"
          class="tab"
          :class="{ active: activeTab === 'schools' }"
          :aria-selected="activeTab === 'schools'"
          @click="activeTab = 'schools'"
        >
          Schule
        </button>
        <button
          type="button"
          role="tab"
          class="tab"
          :class="{ active: activeTab === 'workshops' }"
          :aria-selected="activeTab === 'workshops'"
          @click="activeTab = 'workshops'"
        >
          Workshop
        </button>
        <button
          type="button"
          role="tab"
          class="tab"
          :class="{ active: activeTab === 'partner' }"
          :aria-selected="activeTab === 'partner'"
          @click="activeTab = 'partner'"
        >
          Partner-Portal
        </button>
      </nav>

      <PartnerPortal v-if="activeTab === 'partner'" />

      <section v-show="activeTab === 'organisation'" class="results partners-view">
        <div v-for="org in hostingOrgs" :key="org.id" class="partner-block">
          <h2 class="partner-name">{{ org.name }}</h2>
          <ul class="workshop-cards">
            <li
              v-for="workshop in workshopsForOrg(org.id)"
              :key="workshop.id"
              class="workshop-card"
              :class="{ expanded: expandedWorkshopId === workshop.id }"
            >
            <button
              type="button"
              class="workshop-card-header"
              :aria-expanded="expandedWorkshopId === workshop.id"
              @click="toggleWorkshopExpand(workshop.id)"
            >
              <span class="workshop-card-title">{{ workshop.name }}</span>
              <span class="workshop-card-count">
                {{ schoolsForWorkshopGrouped(workshop.id).length }} {{ schoolsForWorkshopGrouped(workshop.id).length === 1 ? 'Schule' : 'Schulen' }}
              </span>
                <span class="expand-icon" aria-hidden="true">{{ expandedWorkshopId === workshop.id ? '−' : '+' }}</span>
              </button>
              <div v-show="expandedWorkshopId === workshop.id" class="workshop-card-details">
                <ul class="school-list-inline school-list-expandable">
                  <li
                    v-for="group in schoolsForWorkshopGrouped(workshop.id)"
                    :key="group.name"
                    class="school-inline-card-wrapper"
                    :class="{ expanded: expandedSchoolInOrgKey === schoolInOrgExpandKey(workshop.id, group.name) }"
                  >
                    <button
                      type="button"
                      class="school-inline-card school-inline-card-btn"
                      :aria-expanded="expandedSchoolInOrgKey === schoolInOrgExpandKey(workshop.id, group.name)"
                      @click="toggleSchoolInOrgExpand(workshop.id, group.name)"
                    >
                      <span class="school-name">{{ group.name }}</span>
                      <span class="school-type">{{ group.schoolTypes.join(', ') }}</span>
                      <span class="expand-icon" aria-hidden="true">{{ expandedSchoolInOrgKey === schoolInOrgExpandKey(workshop.id, group.name) ? '−' : '+' }}</span>
                    </button>
                    <div v-show="expandedSchoolInOrgKey === schoolInOrgExpandKey(workshop.id, group.name)" class="school-contacts-inline">
                      <h4 class="contacts-inline-title">Ansprechpersonen</h4>
                      <ul v-if="contactsForSchoolGroup(group.ids).length" class="contact-list">
                        <li v-for="c in contactsForSchoolGroup(group.ids)" :key="c.id" class="contact">
                          <span class="contact-name">{{ c.name }}</span>
                          <a v-if="c.email_primary" :href="`mailto:${c.email_primary}`" class="contact-email">{{ c.email_primary }}</a>
                          <a v-else-if="c.email_secondary" :href="`mailto:${c.email_secondary}`" class="contact-email">{{ c.email_secondary }}</a>
                        </li>
                      </ul>
                      <p v-else class="muted">Keine Ansprechpersonen hinterlegt.</p>
                    </div>
                  </li>
                </ul>
                <p v-if="!schoolsForWorkshopGrouped(workshop.id).length" class="muted">Keine Schulen zugeordnet.</p>
              </div>
            </li>
          </ul>
        </div>
      </section>

      <section v-show="activeTab === 'schools'" class="results">
        <p class="results-count">
          {{ groupedSchools.length }} {{ groupedSchools.length === 1 ? 'Schule' : 'Schulen' }}
        </p>
        <ul class="school-list">
          <li
            v-for="group in groupedSchools"
            :key="group.name"
            class="school-card"
            :class="{ expanded: expandedSchoolGroupName === group.name }"
          >
            <button
              type="button"
              class="school-header"
              :aria-expanded="expandedSchoolGroupName === group.name"
              @click="toggleSchoolGroupExpand(group.name)"
            >
              <span class="school-name">{{ group.name }}</span>
              <span class="school-type">{{ group.schoolTypes.join(', ') }}</span>
              <span class="expand-icon" aria-hidden="true">{{ expandedSchoolGroupName === group.name ? '−' : '+' }}</span>
            </button>
            <div v-show="expandedSchoolGroupName === group.name" class="school-details">
              <div v-if="contactsForSchoolGroup(group.ids).length" class="block">
                <h3>Ansprechpersonen</h3>
                <ul class="contact-list">
                  <li v-for="c in contactsForSchoolGroup(group.ids)" :key="c.id" class="contact">
                    <span class="contact-name">{{ c.name }}</span>
                    <a v-if="c.email_primary" :href="`mailto:${c.email_primary}`" class="contact-email">{{ c.email_primary }}</a>
                    <a v-else-if="c.email_secondary" :href="`mailto:${c.email_secondary}`" class="contact-email">{{ c.email_secondary }}</a>
                  </li>
                </ul>
              </div>
              <div v-if="workshopsForSchoolGroup(group.ids).length" class="block">
                <h3>Workshops</h3>
                <ul class="workshop-list">
                  <li v-for="w in workshopsForSchoolGroup(group.ids)" :key="w.id" class="workshop">
                    <span class="workshop-name">{{ w.name }}</span>
                    <span class="workshop-host">{{ w.host_name }}</span>
                  </li>
                </ul>
              </div>
              <p v-if="!contactsForSchoolGroup(group.ids).length && !workshopsForSchoolGroup(group.ids).length" class="muted">
                Keine Kontakte oder Workshops hinterlegt.
              </p>
            </div>
          </li>
        </ul>
      </section>

      <section v-show="activeTab === 'workshops'" class="results workshops-view">
        <p class="results-count">
          {{ workshops.length }} {{ workshops.length === 1 ? 'Workshop' : 'Workshops' }}
        </p>
        <ul class="workshop-cards workshop-list-flat">
          <li
            v-for="workshop in workshops"
            :key="workshop.id"
            class="workshop-card"
            :class="{ expanded: expandedWorkshopInListId === workshop.id }"
          >
            <button
              type="button"
              class="workshop-card-header"
              :aria-expanded="expandedWorkshopInListId === workshop.id"
              @click="toggleWorkshopInListExpand(workshop.id)"
            >
              <span class="workshop-card-title">{{ workshop.name }}</span>
              <span class="workshop-card-host">{{ workshop.host_name }}</span>
              <span class="workshop-card-count">
                {{ schoolsForWorkshopGrouped(workshop.id).length }} {{ schoolsForWorkshopGrouped(workshop.id).length === 1 ? 'Schule' : 'Schulen' }}
              </span>
              <span class="expand-icon" aria-hidden="true">{{ expandedWorkshopInListId === workshop.id ? '−' : '+' }}</span>
            </button>
            <div v-show="expandedWorkshopInListId === workshop.id" class="workshop-card-details">
              <ul class="school-list-inline">
                <li
                  v-for="group in schoolsForWorkshopGrouped(workshop.id)"
                  :key="group.name"
                  class="school-inline-card"
                >
                  <span class="school-name">{{ group.name }}</span>
                  <span class="school-type">{{ group.schoolTypes.join(', ') }}</span>
                </li>
              </ul>
              <p v-if="!schoolsForWorkshopGrouped(workshop.id).length" class="muted">Keine Schulen zugeordnet.</p>
            </div>
          </li>
        </ul>
      </section>
    </template>
  </div>
</template>

<style>
*,
*::before,
*::after {
  box-sizing: border-box;
}

body {
  margin: 0;
  font-family: 'DM Sans', system-ui, sans-serif;
  font-size: 16px;
  line-height: 1.5;
  color: #1a1a1a;
  background: #f5f2ed;
}

.app {
  max-width: 56rem;
  margin: 0 auto;
  padding: 2rem 1.5rem;
}

.header {
  margin-bottom: 2rem;
}

.header h1 {
  margin: 0 0 0.25rem;
  font-size: 1.75rem;
  font-weight: 600;
  letter-spacing: -0.02em;
}

.subtitle {
  margin: 0;
  color: #5c5c5c;
  font-size: 0.95rem;
}

.loading,
.error {
  text-align: center;
  padding: 3rem 1rem;
}

.spinner {
  width: 2.5rem;
  height: 2.5rem;
  margin: 0 auto 1rem;
  border: 3px solid #e0ddd8;
  border-top-color: #2d6a4f;
  border-radius: 50%;
  animation: spin 0.8s linear infinite;
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}

.error {
  background: #fef2f2;
  border-radius: 0.5rem;
  color: #991b1b;
}

.btn {
  margin-top: 0.75rem;
  padding: 0.5rem 1rem;
  font: inherit;
  font-size: 0.9rem;
  color: #fff;
  background: #2d6a4f;
  border: none;
  border-radius: 0.375rem;
  cursor: pointer;
}

.btn:hover {
  background: #1b4332;
}

.tabs {
  display: flex;
  gap: 0.25rem;
  margin-bottom: 1.5rem;
  border-bottom: 1px solid #e0ddd8;
}

.tab {
  padding: 0.6rem 1rem;
  font: inherit;
  font-size: 0.9rem;
  font-weight: 500;
  color: #5c5c5c;
  background: none;
  border: none;
  border-bottom: 2px solid transparent;
  margin-bottom: -1px;
  cursor: pointer;
  transition: color 0.15s, border-color 0.15s;
}

.tab:hover {
  color: #1a1a1a;
}

.tab.active {
  color: #2d6a4f;
  border-bottom-color: #2d6a4f;
}

.results-count {
  margin: 0 0 1rem;
  font-size: 0.9rem;
  color: #5c5c5c;
}

.school-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.school-card {
  background: #fff;
  border-radius: 0.5rem;
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
  overflow: hidden;
}

.school-header {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 0.75rem;
  padding: 1rem 1.25rem;
  font: inherit;
  text-align: left;
  color: inherit;
  background: none;
  border: none;
  cursor: pointer;
  transition: background 0.15s;
}

.school-header:hover {
  background: #faf9f7;
}

.school-name {
  flex: 1;
  font-weight: 600;
  font-size: 1rem;
}

.school-type {
  font-size: 0.85rem;
  color: #5c5c5c;
  font-family: 'JetBrains Mono', monospace;
}

.expand-icon {
  width: 1.5rem;
  height: 1.5rem;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-size: 1.1rem;
  font-weight: 600;
  color: #2d6a4f;
}

.school-details {
  padding: 0 1.25rem 1.25rem;
  border-top: 1px solid #ebe8e4;
}

.school-details .block {
  margin-top: 1rem;
}

.school-details .block:first-child {
  margin-top: 1rem;
}

.school-details h3 {
  margin: 0 0 0.5rem;
  font-size: 0.8rem;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.04em;
  color: #5c5c5c;
}

.contact-list,
.workshop-list {
  list-style: none;
  margin: 0;
  padding: 0;
}

.contact,
.workshop {
  padding: 0.35rem 0;
  font-size: 0.9rem;
}

.contact-name,
.workshop-name {
  display: block;
  font-weight: 500;
}

.contact-email {
  display: block;
  font-size: 0.85rem;
  color: #2d6a4f;
  text-decoration: none;
  font-family: 'JetBrains Mono', monospace;
}

.contact-email:hover {
  text-decoration: underline;
}

.workshop-host {
  font-size: 0.85rem;
  color: #5c5c5c;
}

.muted {
  margin: 1rem 0 0;
  font-size: 0.9rem;
  color: #5c5c5c;
}

/* Partners tab */
.partners-view {
  margin-top: 0;
}

.partner-block {
  margin-bottom: 2.5rem;
}

.partner-block:last-child {
  margin-bottom: 0;
}

.partner-name {
  margin: 0 0 1rem;
  font-size: 1.15rem;
  font-weight: 600;
  color: #1a1a1a;
  letter-spacing: -0.01em;
}

.workshop-cards {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.workshop-card {
  background: #fff;
  border-radius: 0.5rem;
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
  overflow: hidden;
}

.workshop-card-header {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 0.75rem;
  padding: 1rem 1.25rem;
  font: inherit;
  text-align: left;
  color: inherit;
  background: none;
  border: none;
  cursor: pointer;
  transition: background 0.15s;
}

.workshop-card-header:hover {
  background: #faf9f7;
}

.workshop-card-title {
  flex: 1;
  font-weight: 600;
  font-size: 1rem;
}

.workshop-card-count {
  font-size: 0.85rem;
  color: #5c5c5c;
}

.workshop-card-host {
  font-size: 0.85rem;
  color: #5c5c5c;
  font-family: 'JetBrains Mono', monospace;
}

.workshops-view .workshop-list-flat {
  margin-top: 0;
}

.workshop-card-details {
  padding: 0 1.25rem 1.25rem;
  border-top: 1px solid #ebe8e4;
}

.school-list-inline {
  list-style: none;
  margin: 1rem 0 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.school-inline-card {
  padding: 0.6rem 0.75rem;
  background: #faf9f7;
  border-radius: 0.375rem;
  font-size: 0.9rem;
  display: flex;
  align-items: center;
  gap: 0.75rem;
}

.school-inline-card .school-name {
  font-weight: 500;
}

.school-inline-card .school-type {
  font-size: 0.8rem;
  font-family: 'JetBrains Mono', monospace;
  color: #5c5c5c;
}

/* Expandable school under Organisation → Workshop */
.school-list-expandable {
  gap: 0.5rem;
}

.school-inline-card-wrapper {
  display: flex;
  flex-direction: column;
  gap: 0;
}

.school-inline-card-btn {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 0.75rem;
  padding: 0.6rem 0.75rem;
  font: inherit;
  text-align: left;
  color: inherit;
  background: #faf9f7;
  border: none;
  border-radius: 0.375rem;
  cursor: pointer;
  transition: background 0.15s;
}

.school-inline-card-btn:hover {
  background: #f0ede8;
}

.school-inline-card-btn .school-name {
  flex: 1;
  font-weight: 500;
}

.school-inline-card-btn .expand-icon {
  width: 1.25rem;
  height: 1.25rem;
  font-size: 1rem;
}

.school-contacts-inline {
  margin-top: 0.5rem;
  margin-left: 0.75rem;
  padding: 0.75rem 1rem;
  background: #fff;
  border-radius: 0.375rem;
  border: 1px solid #ebe8e4;
}

.contacts-inline-title {
  margin: 0 0 0.5rem;
  font-size: 0.75rem;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.04em;
  color: #5c5c5c;
}

.school-contacts-inline .contact-list {
  list-style: none;
  margin: 0;
  padding: 0;
}

.school-contacts-inline .contact {
  padding: 0.35rem 0;
  font-size: 0.9rem;
}

.school-contacts-inline .contact-email {
  display: block;
  font-size: 0.85rem;
  color: #2d6a4f;
  text-decoration: none;
  font-family: 'JetBrains Mono', monospace;
}

.school-contacts-inline .contact-email:hover {
  text-decoration: underline;
}
</style>
