# Member Data Loader

Loads member, condition, and medication CSVs, validates before writing, deduplicates on reupload, and provides a UI for browsing and editing the results. Rails 8 API + React with Vite, SQLite.

## Running it

Prereqs: Ruby 3.3.1, Node 20+. 

In two separate terminals:

```
cd backend
bundle install
bin/rails db:prepare
bin/rails server
```

```
cd frontend
npm install
npm run dev
```

Open http://localhost:5173

## Testing
```
cd backend
bundle exec rspec
```

## Sample data
```
cd backend
bin/rails sample_data:generate
```
Writes a self contained set into `sample_data/<timestamp>/`. Run it again and you get a brand new set of CSVs, while earlier runs stay on disk untouched.

Each generated set uses random member_ids, so loading a second set adds new members instead of overwriting the first. Within a set, members.csv, conditions.csv, and medications.csv are fully valid. Loading is all or nothing, so designed failures live in companion files:

- members_update.csv: three ID matches with changed data, plus one identity quad match under a new ID
- members_invalid_rows.csv: good rows, then two bad rows with several defects each. All errors report at once.
- conditions/medications_invalid_rows.csv: missing required fields and a blank member_id
- members_bad_headers.csv, malformed.csv, members_ragged_row.csv: wrong header, unparseable CSV, wrong column count

Upload the files in any order. It's fine to load conditions.csv or medications.csv before members.csv, and the design decisions below explain how that works.

## Design decisions

### Loading

**All or nothing.** Any problem rejects the whole file with the full error list so only a fully valid file will be loaded.

**Errors are ephemeral.** Failed uploads return their error list in the response, and only successful loads reach the Files tab. A persisted error log is at the top of the next steps list.

### Identity and dedup

**Upload order doesn't matter.** Children always store the CSV's member_id in a `member_external_id` column, and when their member exists they also link to it by foreign key. If a child arrives early, it loads as an orphan and gets claimed when its member shows up. Renames via quad match resync the stored ids and claim any orphans waiting under the new id. When a claimed orphan collides with a code the member already has, the member's own record wins.

**Dedup, overwrite on match.** Members match by member_id first, then by first + last + DOB + gender, and the ID match wins any conflict between the two. Overwriting is a full replace, so a blank in the new file clears the stored value. When one file repeats a member, the last row wins. Children match on member_id plus code, which makes reuploading a file idempotent.

**No uniqueness validations.** They'd falsely reject legitimate overwrites during the validate pass. Instead unique indexes are the guard.

### Editing

**member_id isn't editable in the UI.** Everything else is, including adding and deleting conditions and medications. Identity changes only through file loads, where dedup handles the consequences.

**Date Loaded is its own column.** The importer sets `loaded_at` only when a load actually inserts or changes something, so reuploading an identical file doesn't move it. Manual edits bump `updated_at` instead.

## What I'd do next

Near term:

- Persisted upload statuses and a row level error log
- Orphan visibility: "loaded 30, 4 awaiting their member" in upload responses, an orphans view, monitoring on orphan counts
- Case and whitespace normalization on inputs. "tx" and "m" currently reject.

Architecture:

- Adding a file type or column is one header map entry plus a model, with no change to the importer itself.
- Formats like Excel, JSON, or FHIR slot in behind a parse seam. Since the importer only sees rows and headers, every format adapter shares the same validation and load logic.
- At volume: Postgres, uploads as background jobs with persisted statuses, child loads batched with `upsert_all` once errors move to the persisted log

## AI usage

Built with Claude Code

We wrote and argued the implementation plan together before any code existed and the design calls were mine including all or nothing loading, the dedup keys, the move to real foreign keys, and the external id redesign that makes upload order irrelevant. The workflow was propose => explain => approve. Every change was explained in chat before it was written and I pushed back where drafts overengineered. The importer and the sample data generator both got rewritten simpler at my direction. Each commit was reviewed and approved individually. Before finishing I ran multiple adversarial multi-agent reviews over the whole codebase and applied the fixes worth taking.
