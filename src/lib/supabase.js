import { createClient } from '@supabase/supabase-js'

// Publishable key: darf im Browser stehen, der Schutz kommt aus Row Level Security.
const url = import.meta.env.VITE_SUPABASE_URL
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY

export const supabaseConfigured = Boolean(url && key)
export const supabase = supabaseConfigured ? createClient(url, key) : null
