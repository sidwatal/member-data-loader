import { useEffect, useState } from 'react'
import { getJSON } from '../api'

const FIELDS = [
  ['Member ID', 'member_id'],
  ['First Name', 'first_name'],
  ['Last Name', 'last_name'],
  ['Date of Birth', 'date_of_birth'],
  ['Gender', 'gender'],
  ['Language', 'language'],
  ['Phone', 'phone'],
  ['Address 1', 'address1'],
  ['Address 2', 'address2'],
  ['City', 'city'],
  ['State', 'state'],
  ['Zip', 'zip'],
  ['Email', 'email'],
]

export default function MemberDetail({ id, onBack }) {
  const [member, setMember] = useState(null)

  useEffect(() => {
    getJSON(`/members/${id}`).then(setMember)
  }, [id])

  if (!member) return <p>Loading…</p>

  return (
    <section className="card">
      <button onClick={onBack}>‹ Back to members</button>
      <h3>
        {member.first_name} {member.last_name}
      </h3>

      <dl className="member-fields">
        {FIELDS.map(([label, key]) => (
          <div key={key}>
            <dt>{label}</dt>
            <dd>{member[key] || '—'}</dd>
          </div>
        ))}
      </dl>

      <h4>Conditions</h4>
      {member.conditions.length === 0 ? (
        <p>None</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Diagnosis</th>
              <th>Code</th>
              <th>Active</th>
            </tr>
          </thead>
          <tbody>
            {member.conditions.map((condition) => (
              <tr key={condition.id}>
                <td>{condition.diagnosis}</td>
                <td>{condition.code}</td>
                <td>{condition.active ? 'Yes' : 'No'}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      <h4>Medications</h4>
      {member.medications.length === 0 ? (
        <p>None</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Medication</th>
              <th>Code</th>
              <th>Dosage</th>
              <th>Route</th>
              <th>Frequency</th>
            </tr>
          </thead>
          <tbody>
            {member.medications.map((medication) => (
              <tr key={medication.id}>
                <td>{medication.medication}</td>
                <td>{medication.code}</td>
                <td>{medication.dosage || '—'}</td>
                <td>{medication.route || '—'}</td>
                <td>{medication.frequency || '—'}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  )
}
