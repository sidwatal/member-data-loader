import { useState } from 'react'
import FilesTab from './components/FilesTab'

export default function App() {
  const [tab, setTab] = useState('files')

  return (
    <main className="container">
      <h1>Member Data Loader</h1>
      <nav className="tabs">
        <button className={tab === 'files' ? 'active' : ''} onClick={() => setTab('files')}>
          Files
        </button>
        <button className={tab === 'data' ? 'active' : ''} onClick={() => setTab('data')}>
          Data
        </button>
      </nav>
      {tab === 'files' ? <FilesTab /> : <p>Data tab arrives in the next commit.</p>}
    </main>
  )
}
