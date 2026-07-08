import { useState } from 'react'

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
      {tab === 'files' ? <p>Files tab coming soon.</p> : <p>Data tab coming soon.</p>}
    </main>
  )
}
