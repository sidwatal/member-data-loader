import { useEffect, useState } from 'react'
import { getJSON, sendJSON } from '../api'

const MEMBER_FIELDS = [
  { label: 'Member ID', key: 'member_external_id', readOnly: true },
  { label: 'First Name', key: 'first_name' },
  { label: 'Last Name', key: 'last_name' },
  { label: 'Date of Birth', key: 'date_of_birth', type: 'date' },
  { label: 'Gender', key: 'gender', options: ['M', 'F', 'U'] },
  { label: 'Language', key: 'language', options: ['', 'English', 'Spanish', 'Other'] },
  { label: 'Phone', key: 'phone' },
  { label: 'Address 1', key: 'address1' },
  { label: 'Address 2', key: 'address2' },
  { label: 'City', key: 'city' },
  { label: 'State', key: 'state' },
  { label: 'Zip', key: 'zip' },
  { label: 'Email', key: 'email' },
]

const CONDITION_FIELDS = [
  { label: 'Diagnosis', key: 'diagnosis' },
  { label: 'Code', key: 'code' },
  { label: 'Active', key: 'active', type: 'checkbox' },
]

const MEDICATION_FIELDS = [
  { label: 'Medication', key: 'medication' },
  { label: 'Code', key: 'code' },
  { label: 'Dosage', key: 'dosage' },
  { label: 'Route', key: 'route' },
  { label: 'Frequency', key: 'frequency' },
]

function formValues(member) {
  return Object.fromEntries(MEMBER_FIELDS.map((field) => [field.key, member[field.key] ?? '']))
}

function emptyDraft(fields) {
  return Object.fromEntries(
    fields.map((field) => [field.key, field.type === 'checkbox' ? false : '']),
  )
}

function ErrorList({ errors }) {
  if (!errors?.length) return null

  return (
    <ul className="upload-errors">
      {errors.map((error) => (
        <li key={error}>{error}</li>
      ))}
    </ul>
  )
}

function ChildSection({ title, fields, rows, onAdd, onDelete }) {
  const [draft, setDraft] = useState(() => emptyDraft(fields))
  const [errors, setErrors] = useState(null)

  const handleAdd = async (event) => {
    event.preventDefault()
    const result = await onAdd(draft)
    if (result.ok) {
      setDraft(emptyDraft(fields))
      setErrors(null)
    } else {
      setErrors(result.errors)
    }
  }

  return (
    <>
      <h4>{title}</h4>
      <table>
        <thead>
          <tr>
            {fields.map((field) => (
              <th key={field.key}>{field.label}</th>
            ))}
            <th />
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.id}>
              {fields.map((field) => (
                <td key={field.key}>
                  {field.type === 'checkbox' ? (row[field.key] ? 'Yes' : 'No') : row[field.key] || '—'}
                </td>
              ))}
              <td>
                <button onClick={() => onDelete(row.id)}>Delete</button>
              </td>
            </tr>
          ))}
          {rows.length === 0 && (
            <tr>
              <td colSpan={fields.length + 1}>None</td>
            </tr>
          )}
        </tbody>
      </table>
      <form onSubmit={handleAdd} className="child-add-form">
        {fields.map((field) =>
          field.type === 'checkbox' ? (
            <label key={field.key} className="checkbox-label">
              <input
                type="checkbox"
                checked={draft[field.key]}
                onChange={(event) => setDraft({ ...draft, [field.key]: event.target.checked })}
              />
              {field.label}
            </label>
          ) : (
            <input
              key={field.key}
              type="text"
              placeholder={field.label}
              value={draft[field.key]}
              onChange={(event) => setDraft({ ...draft, [field.key]: event.target.value })}
            />
          ),
        )}
        <button type="submit">Add</button>
      </form>
      <ErrorList errors={errors} />
    </>
  )
}

export default function MemberDetail({ id, onBack }) {
  const [member, setMember] = useState(null)
  const [form, setForm] = useState(null)
  const [loadFailed, setLoadFailed] = useState(false)
  const [saveResult, setSaveResult] = useState(null)

  useEffect(() => {
    getJSON(`/members/${id}`)
      .then((data) => {
        setMember(data)
        setForm(formValues(data))
      })
      .catch(() => setLoadFailed(true))
  }, [id])

  const saveMember = async (event) => {
    event.preventDefault()
    try {
      const result = await sendJSON('PATCH', `/members/${id}`, { member: form })
      if (result.ok) {
        setMember(result.body)
        setForm(formValues(result.body))
        setSaveResult({ ok: true })
      } else {
        setSaveResult({ ok: false, errors: result.body.errors })
      }
    } catch {
      setSaveResult({ ok: false, errors: ['Save failed — is the backend running?'] })
    }
  }

  const addChild = (path, paramKey, listKey) => async (draft) => {
    try {
      const result = await sendJSON('POST', path, { [paramKey]: draft })
      if (result.ok) {
        setMember((current) => ({ ...current, [listKey]: [...current[listKey], result.body] }))
        return { ok: true }
      }
      return { ok: false, errors: result.body.errors }
    } catch {
      return { ok: false, errors: ['Request failed — is the backend running?'] }
    }
  }

  const deleteChild = (basePath, listKey) => async (childId) => {
    try {
      const result = await sendJSON('DELETE', `${basePath}/${childId}`)
      if (result.ok) {
        setMember((current) => ({
          ...current,
          [listKey]: current[listKey].filter((row) => row.id !== childId),
        }))
      }
    } catch {
      // failed delete leaves the row in place
    }
  }

  return (
    <section className="card">
      <button onClick={onBack}>‹ Back to members</button>
      {loadFailed && <p className="upload-errors">Could not load this member.</p>}
      {!loadFailed && !member && <p>Loading…</p>}
      {member && (
        <>
          <h3>
            {member.first_name} {member.last_name}
          </h3>

          <form onSubmit={saveMember}>
            <div className="member-fields">
              {MEMBER_FIELDS.map((field) => (
                <label key={field.key}>
                  {field.label}
                  {field.options ? (
                    <select
                      value={form[field.key]}
                      onChange={(event) => setForm({ ...form, [field.key]: event.target.value })}
                    >
                      {field.options.map((option) => (
                        <option key={option} value={option}>
                          {option === '' ? '—' : option}
                        </option>
                      ))}
                    </select>
                  ) : (
                    <input
                      type={field.type ?? 'text'}
                      value={form[field.key]}
                      readOnly={field.readOnly}
                      onChange={
                        field.readOnly
                          ? undefined
                          : (event) => setForm({ ...form, [field.key]: event.target.value })
                      }
                    />
                  )}
                </label>
              ))}
            </div>
            <button type="submit">Save Member</button>
            {saveResult?.ok && <span className="upload-success"> Saved ✓</span>}
          </form>
          <ErrorList errors={saveResult && !saveResult.ok ? saveResult.errors : null} />

          <ChildSection
            title="Conditions"
            fields={CONDITION_FIELDS}
            rows={member.conditions}
            onAdd={addChild(`/members/${id}/conditions`, 'condition', 'conditions')}
            onDelete={deleteChild('/conditions', 'conditions')}
          />
          <ChildSection
            title="Medications"
            fields={MEDICATION_FIELDS}
            rows={member.medications}
            onAdd={addChild(`/members/${id}/medications`, 'medication', 'medications')}
            onDelete={deleteChild('/medications', 'medications')}
          />
        </>
      )}
    </section>
  )
}
