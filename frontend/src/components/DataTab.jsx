import { useState } from 'react'
import DataTable from './DataTable'
import MemberDetail from './MemberDetail'

// The spec's format: "Address 1 Address 2, City, ST xxxxx" — address2 joins
// only when present, so blank optionals don't leave a stray double space.
export function formatAddress(member) {
  const street = [member.address1, member.address2].filter(Boolean).join(' ')
  return `${street}, ${member.city}, ${member.state} ${member.zip}`
}

const COLUMNS = [
  { key: 'member_external_id', label: 'Member ID', nowrap: true, sortable: true },
  { key: 'first_name', label: 'First Name', sortable: true },
  { key: 'last_name', label: 'Last Name', sortable: true },
  // Rendered as the raw YYYY-MM-DD string: a date-only string through
  // new Date() parses as UTC midnight and shifts a day west of UTC.
  { key: 'date_of_birth', label: 'Date of Birth', nowrap: true, sortable: true },
  { key: 'gender', label: 'Gender', sortable: true },
  { key: 'phone', label: 'Phone', nowrap: true },
  { key: 'address', label: 'Address', render: formatAddress },
  {
    key: 'loaded_at',
    label: 'Date Loaded',
    sortable: true,
    render: (member) => new Date(member.loaded_at).toLocaleDateString(),
  },
]

export default function DataTab() {
  const [selectedId, setSelectedId] = useState(null)
  const [refreshKey, setRefreshKey] = useState(0)

  // Closing the detail refreshes the table so edits appear immediately.
  const closeDetail = () => {
    setSelectedId(null)
    setRefreshKey((count) => count + 1)
  }

  // The table stays mounted (hidden) while the detail is open, so its
  // search/sort/page state survives the round trip.
  return (
    <>
      {selectedId && <MemberDetail id={selectedId} onBack={closeDetail} />}
      <div className="card" hidden={selectedId != null}>
        <DataTable
          path="/members"
          columns={COLUMNS}
          searchPlaceholder="Search name or member ID…"
          refreshKey={refreshKey}
          onRowAction={(member) => setSelectedId(member.id)}
          actionLabel="Edit"
        />
      </div>
    </>
  )
}
