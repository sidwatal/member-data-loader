import { useEffect, useState } from 'react'
import { getJSON } from '../api'

const SEARCH_DEBOUNCE_MS = 300

export default function DataTable({
  path,
  columns,
  searchPlaceholder,
  refreshKey = 0,
  onRowAction,
  actionLabel,
}) {
  const [rows, setRows] = useState([])
  const [meta, setMeta] = useState({ total: 0, page: 1, pages: 1 })
  const [page, setPage] = useState(1)
  const [searchText, setSearchText] = useState('')
  const [sortColumn, setSortColumn] = useState(null)
  const [sortDirection, setSortDirection] = useState('desc')

  useEffect(() => {
    const fetchRows = async () => {
      const data = await getJSON(path, {
        page,
        q: searchText,
        sort: sortColumn,
        dir: sortDirection,
      })
      setRows(data.records)
      setMeta(data.meta)
    }

    // Debounce only while typing a search; page and sort clicks fetch immediately.
    const delay = searchText ? SEARCH_DEBOUNCE_MS : 0
    const timer = setTimeout(fetchRows, delay)
    return () => clearTimeout(timer)
  }, [path, page, searchText, sortColumn, sortDirection, refreshKey])

  const handleSearchChange = (event) => {
    setSearchText(event.target.value)
    setPage(1)
  }

  const handleSortClick = (column) => {
    if (!column.sortable) return

    if (sortColumn === column.key) {
      setSortDirection(sortDirection === 'asc' ? 'desc' : 'asc')
    } else {
      setSortColumn(column.key)
      setSortDirection('asc')
    }
    setPage(1)
  }

  const sortIndicator = (column) => {
    if (sortColumn !== column.key) return ''
    return sortDirection === 'asc' ? ' ↑' : ' ↓'
  }

  const cellContent = (row, column) => (column.render ? column.render(row) : row[column.key])

  return (
    <>
      <input
        type="search"
        placeholder={searchPlaceholder}
        value={searchText}
        onChange={handleSearchChange}
      />
      <table>
        <thead>
          <tr>
            {columns.map((column) => (
              <th
                key={column.key}
                onClick={() => handleSortClick(column)}
                className={column.sortable ? 'sortable' : undefined}
              >
                {column.label}
                {sortIndicator(column)}
              </th>
            ))}
            {onRowAction && <th />}
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.id}>
              {columns.map((column) => (
                <td key={column.key} className={column.nowrap ? 'nowrap' : undefined}>
                  {cellContent(row, column)}
                </td>
              ))}
              {onRowAction && (
                <td>
                  <button onClick={() => onRowAction(row)}>{actionLabel}</button>
                </td>
              )}
            </tr>
          ))}
          {rows.length === 0 && (
            <tr>
              <td colSpan={columns.length + 1}>No records</td>
            </tr>
          )}
        </tbody>
      </table>
      <div className="pagination">
        <button disabled={page <= 1} onClick={() => setPage(page - 1)}>
          ‹ Prev
        </button>
        <span>
          Page {meta.page} of {Math.max(meta.pages, 1)} · {meta.total} total
        </span>
        <button disabled={page >= meta.pages} onClick={() => setPage(page + 1)}>
          Next ›
        </button>
      </div>
    </>
  )
}
