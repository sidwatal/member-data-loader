const API_BASE = '/api'

function buildQueryString(params) {
  const presentEntries = Object.entries(params).filter(
    ([, value]) => value !== '' && value != null,
  )
  if (presentEntries.length === 0) return ''

  return `?${new URLSearchParams(presentEntries)}`
}

export async function getJSON(path, params = {}) {
  const url = `${API_BASE}${path}${buildQueryString(params)}`
  const response = await fetch(url)
  if (!response.ok) throw new Error(`Request failed: ${response.status}`)

  return response.json()
}

export async function sendJSON(method, path, body) {
  const response = await fetch(`${API_BASE}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  })
  if (response.status === 204) return { ok: true, body: null }

  return { ok: response.ok, body: await response.json() }
}

export async function uploadFile(fileType, file) {
  const formData = new FormData()
  formData.append('file_type', fileType)
  formData.append('file', file)

  const response = await fetch(`${API_BASE}/uploads`, { method: 'POST', body: formData })
  return { ok: response.ok, body: await response.json() }
}
