import { useState } from 'react'
import DataTable from './DataTable'
import { uploadFile } from '../api'

const FILE_TYPES = [
  { value: 'members', label: 'Members' },
  { value: 'conditions', label: 'Conditions' },
  { value: 'medications', label: 'Medications' },
]

const COLUMNS = [
  { key: 'file_name', label: 'File Name', sortable: true },
  { key: 'file_type', label: 'Type' },
  {
    key: 'created_at',
    label: 'Date Loaded',
    sortable: true,
    nowrap: true,
    render: (upload) => new Date(upload.created_at).toLocaleString(),
  },
]

function UploadResult({ result }) {
  if (!result) return null

  if (result.ok) {
    return <p className="upload-success">Loaded {result.body.loaded} rows ✓</p>
  }

  return (
    <ul className="upload-errors">
      {(result.body.errors ?? ['Upload failed (server error)']).map((error) => (
        <li key={error}>{error}</li>
      ))}
    </ul>
  )
}

export default function FilesTab() {
  const [fileType, setFileType] = useState('members')
  const [selectedFile, setSelectedFile] = useState(null)
  const [uploadResult, setUploadResult] = useState(null)
  const [isUploading, setIsUploading] = useState(false)
  const [refreshKey, setRefreshKey] = useState(0)

  const handleUpload = async (event) => {
    event.preventDefault()
    if (!selectedFile) return

    setIsUploading(true)
    try {
      const result = await uploadFile(fileType, selectedFile)
      setUploadResult(result)
      if (result.ok) setRefreshKey((count) => count + 1)
    } catch {
      setUploadResult({ ok: false, body: { errors: ['Upload failed — is the backend running?'] } })
    } finally {
      setIsUploading(false)
    }
  }

  return (
    <section className="card">
      <form onSubmit={handleUpload} className="upload-form">
        <select value={fileType} onChange={(event) => setFileType(event.target.value)}>
          {FILE_TYPES.map((type) => (
            <option key={type.value} value={type.value}>
              {type.label}
            </option>
          ))}
        </select>
        <input
          type="file"
          accept=".csv"
          onChange={(event) => setSelectedFile(event.target.files[0] ?? null)}
        />
        <button type="submit" disabled={!selectedFile || isUploading}>
          {isUploading ? 'Uploading…' : 'Upload'}
        </button>
      </form>

      <UploadResult result={uploadResult} />

      <DataTable
        path="/uploads"
        columns={COLUMNS}
        searchPlaceholder="Search file name…"
        refreshKey={refreshKey}
      />
    </section>
  )
}
