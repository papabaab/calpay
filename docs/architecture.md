---
date: December 2026
title: "Calpay: Software Architecture Document"
---

# Calpay: Software Architecture Document

![arc42](images/arc42-logo.svg)

Version 0.3, 25 December 2026. Status: assumptions reviewed by the owner, awaiting approval of the whole document. Version 0.3 adds the optional category from the mockup and a category for transfer fees.

**About arc42**

arc42, the template for documentation of software and system architecture.

Template Version 9.1.3-EN (based upon AsciiDoc version), November 2026.

Created, maintained and © by Dr. Peter Hruschka, Dr. Gernot Starke and contributors. See <https://arc42.org>.

**How to read this document**

- Choices the interview did not cover were first written as assumptions. The owner reviewed them on 25 December 2026. The outcome is in [section 11.3](#113-reviewed-assumptions).
- Requirements are numbered `FR-…`, quality scenarios `QS-…`, decisions `ADR-…` and risks `R-…`.
- "The owner" is the person the app is built for and who approves this document.

---

# 1. Introduction and Goals

Calpay is a personal finance app for Android. It records income and expenses quickly, shows where the money went, and helps plan what comes next. Data stays on the phone. AI helps with typing, never with deciding.

It answers three problems the owner named:

1. The money is gone at the end of the month and it is unclear on what.
2. Recording expenses takes too long, so tracking gets abandoned.
3. Bills, savings goals and obligations are hard to plan for.

## 1.1 Requirements Overview

**Recording**

| ID | Requirement |
|---|---|
| FR-01 | Record an expense or income with amount, account, date, optional category and optional note. |
| FR-02 | Add an expense while the app is locked, without seeing balances or history. |
| FR-03 | Record an amount in a foreign currency and convert it to FCFA. |
| FR-04 | Move money between accounts (for example bank to cash), with an optional fee. |
| FR-05 | Split one expense across several categories. |
| FR-06 | Create an expense draft from a photo of a receipt. |
| FR-07 | Create several entry drafts from a quick text list. |
| FR-08 | Edit and delete entries. |

**Viewing**

| ID | Requirement |
|---|---|
| FR-09 | Show cashflow (in, out, net) by day, week, month and year. This is the home screen. |
| FR-10 | Break cashflow down by category. |
| FR-11 | Show every account with its current balance: cash, mobile money, bank and cards, crypto. |
| FR-12 | Update the value of a crypto account by hand. |

**Planning**

| ID | Requirement |
|---|---|
| FR-13 | Set a budget per category, from a week to a year (a month by default), and warn when it is nearly used up. What was already spent before the period can be counted in it. |
| FR-14 | Define recurring entries and be reminded before they are due. |
| FR-15 | Define savings goals with a target amount and date, see progress and how much to set aside each month. |

**Assistant**

| ID | Requirement |
|---|---|
| FR-16 | Ask questions about one's own money in a chat and get an answer based on real figures. |
| FR-17 | Create entry drafts from the chat. |

**Account and data**

| ID | Requirement |
|---|---|
| FR-18 | Use the app without an account or internet. A Google account is asked only for the automatic backup to Google Drive. |
| FR-19 | Unlock with fingerprint, face or the phone's own screen lock. |
| FR-20 | Export an encrypted backup file and restore it on another phone. |
| FR-21 | Use the app in French or English. |

**Out of scope for version 1:** online sync, iPhone (added after it, see [7.3](#73-iphone)), live crypto prices, crypto gains and losses, debts and loans, shared accounts, CSV export, spending-pattern alerts, financial coaching and any investment advice.

## 1.2 Quality Goals

All four matter to the owner. When they conflict, the higher one wins. The owner set this order.

| Rank | Quality goal | What it means for Calpay |
|---|---|---|
| 1 | Speed of entry | A cash expense takes about 5 seconds, from opening the app to saved. |
| 2 | Correct and never lost | Balances are right to the franc. No saved entry disappears after a crash, an update or a restore. |
| 3 | Privacy and security | Data is encrypted on the phone, and only what a feature needs is sent out. |
| 4 | Easy to extend | Online sync can be added later without rewriting the features. |

What "speed first" changes:

- Quick add never gets an extra mandatory step, even one that would make the data tidier. Details can be completed later.
- An expense can be added without unlocking. This is limited to adding: reading data always needs an unlock.

What it does not change: the money rules in [8.1](#81-money-rules) and the all-or-nothing saves. They run inside the save itself and ask nothing of the owner, so they are never traded for speed.

## 1.3 Stakeholders

| Role | Contact | Expectations |
|---|---|---|
| Owner and first user | Project owner | Fast entry, a clear view of cashflow, control over what AI does, review before each project phase. |
| Developer | Project owner, with AI coding assistance | Clear decisions, few layers, tasks that can be built and tested one at a time. |
| Future public users | None yet | Onboarding, privacy policy, account deletion, no use of their data by the AI provider. |

---

# 2. Architecture Constraints

| Constraint | Origin | Consequence |
|---|---|---|
| Built with Flutter | Owner's decision | One Dart codebase for Android and iPhone. |
| Android first | Owner's decision | Only Android is tested in version 1. Avoid Android-only code where a Flutter package covers both. |
| Data stored on the phone only | Owner's decision | No server. Backup is the only protection against losing the phone. |
| AI through the Firebase AI Logic client SDK | Owner's decision | AI needs internet. The Gemini key stays on Google's side and is never in the app. |
| Gemini free tier | Owner's decision | No cost, limited quotas, and Google may use what is sent (see [R-01](#111-risks)). |
| Google account optional | Owner's decision, 28 December 2026 | First launch works offline. See [ADR-10](#adr-10-google-account-optional). |
| French and English | Owner's decision | No text written directly in widgets. |
| Calendar month | Owner's decision | Months always start on the 1st. Budgets follow the calendar: weeks, months, quarters, half-years and years. |
| Flutter 3.44 and Dart 3.12 or newer | Current Firebase packages | The installed toolchain (3.44.1 / 3.12.1) meets this. |
| Own repository and own Firebase project | Project isolation | Nothing is shared with other projects. |

---

# 3. Context and Scope

## 3.1 Business Context

```mermaid
flowchart LR
    user(["Owner"])
    calpay["Calpay<br/>personal finance app"]
    google["Google account"]
    gemini["Gemini AI"]
    storage["Place chosen for backups<br/>(Drive, SD card, computer)"]
    drive["Owner's Google Drive<br/>(automatic backups)"]

    user -->|"expenses, income, receipts, questions"| calpay
    calpay -->|"cashflow, balances, budgets, drafts to review"| user
    calpay -->|"account choice, for Drive only"| google
    google -->|"identity"| calpay
    calpay -->|"receipt photo, typed text, needed totals"| gemini
    gemini -->|"proposed entries, worded answers"| calpay
    calpay -->|"encrypted backup file"| storage
    storage -->|"backup to restore"| calpay
    calpay -->|"encrypted backup file, if turned on"| drive
```

**What crosses each border**

| Partner | Sent by Calpay | Received | Never sent |
|---|---|---|---|
| Google account, only if the owner turns on Drive | Request to choose an account | User ID, name, email | Any financial data |
| Gemini AI | One receipt photo, or the typed text, plus category, account and goal names, and only the totals needed to answer a question | Structured drafts, or an answer in words | Full history, database, backup file, account numbers |
| Backup location | One encrypted file | The same file at restore | The password or the phone's key |
| Google Drive, only if the owner turns it on | The same encrypted file, its name with the date, and requests to put old ones in the bin | The IDs of the files Calpay has made | The password, the phone's key, anything in clear |

Calpay has no field for bank account or card numbers. A receipt photo can still show part of a card number or a loyalty name, so the capture screen allows cropping before sending.

## 3.2 Technical Context

```mermaid
flowchart LR
    subgraph phone["Android phone"]
        app["Calpay (Flutter)"]
        db[("Encrypted SQLite file")]
        ks["Android Keystore"]
        bio["Biometric or screen lock"]
        cam["Camera and photo picker"]
        notif["Local notifications"]
        saf["Android file picker"]
    end
    auth["Google sign-in"]
    check["Firebase App Check"]
    ai["Firebase AI Logic proxy"]
    gem["Gemini Developer API"]

    app --- db
    app --- ks
    app --- bio
    app --- cam
    app --- notif
    app --- saf
    app -->|HTTPS| auth
    app -->|HTTPS| check
    app -->|HTTPS| ai
    ai --> gem
```

| Input or output | Channel |
|---|---|
| Google account, for Drive only | Google sign-in on the phone. Nothing is created at Firebase |
| Receipt reading, quick list, chat | `firebase_ai` SDK over HTTPS, through Google's proxy |
| Proof that requests come from the real app | Firebase App Check with Play Integrity |
| Database key | Android Keystore or iPhone Keychain, through `flutter_secure_storage` |
| Unlock | `local_auth` |
| Reminders | Notifications scheduled on the phone with flutter_local_notifications, no push server |
| Backup and restore | Android file picker, so the owner chooses the location |
| Automatic backup | Google Drive API v3 over HTTPS, with the `drive.file` access: only the files made by Calpay |

---

# 4. Solution Strategy

| Quality goal | Approach | Details |
|---|---|---|
| Speed of entry | A locked app opens on quick add, unlocking leads to Cashflow. The app remembers the last account, works offline, and hands long typing to AI drafts | [6.1](#61-quick-add-while-locked), [ADR-04](#adr-04-the-lock-guards-the-screens-not-the-database-key) |
| Correct and never lost | Whole-number amounts, balances calculated from entries, all-or-nothing saves, database constraints, tested migrations, encrypted backup | [8.1](#81-money-rules), [ADR-01](#adr-01-drift-with-an-encrypted-sqlite-database), [ADR-03](#adr-03-money-rules), [ADR-05](#adr-05-password-protected-backup-file) |
| Privacy and security | Encrypted database including photos, a lock on all reading screens, one single exit point for AI data | [8.2](#82-security-and-privacy), [ADR-07](#adr-07-ai-proposes-the-app-decides) |
| Easy to extend | Screens talk to repositories, never to the database; every record is ready for sync | [5.1](#51-whitebox-overall-system), [ADR-09](#adr-09-ready-for-sync-without-building-it) |

Main technology choices:

| Need | Choice |
|---|---|
| App framework | Flutter |
| Local data | Drift on SQLite, encrypted with SQLite3MultipleCiphers |
| State and dependency injection | Riverpod |
| Navigation | GoRouter |
| Google account, for Drive only | `google_sign_in` |
| AI | Firebase AI Logic with the Gemini Developer API |

The guiding rule is to build the smallest version that meets the goals. Sync and a server are prepared for, not built.

---

# 5. Building Block View

## 5.1 Whitebox Overall System

```mermaid
flowchart TB
    subgraph ui["Features (screens and Riverpod notifiers)"]
        lock["Access<br/>first launch, lock"]
        entries["Entries<br/>quick add, edit, transfers"]
        cash["Cashflow<br/>home, categories"]
        accounts["Accounts"]
        planning["Planning<br/>budgets, recurring, goals"]
        receipts["Receipts<br/>capture, queue"]
        assistant["Assistant<br/>chat, quick list"]
        backup["Backup"]
    end

    subgraph core["Core"]
        repos["Repositories"]
        money["Money rules"]
        ai["AI gateway"]
        data[("Encrypted database")]
    end

    entries --> repos
    cash --> repos
    accounts --> repos
    planning --> repos
    receipts --> repos
    receipts --> ai
    assistant --> repos
    assistant --> ai
    backup --> data
    lock --> repos
    repos --> money
    repos --> data
    ai -->|"figures for chat"| repos
    ai -->|HTTPS| firebase["Firebase AI Logic"]
```

**Motivation.** Two layers are enough. Features hold screens and their state. Core holds everything that must be right regardless of the screen. There are no use case classes that only forward a call, and no interfaces with a single implementation.

**Two rules keep it healthy**

1. Features never touch the database directly. The one exception is Backup, which works on the whole file.
2. Only the AI gateway may call Firebase AI Logic. What leaves the phone can therefore be reviewed in one place.

### Access

- **Responsibility:** first launch, lock and unlock, choice of a Google account for Drive.
- **Interface:** the current access state: welcome, first accounts to create, locked or unlocked. GoRouter uses it to decide which screens are reachable.
- **Fulfils:** FR-02, FR-18, FR-19.

### Entries

- **Responsibility:** quick add, full entry form, transfers, splits, and the shared **draft review screen** used by quick list and chat. A receipt is one entry: it is reviewed in the full entry form, with its photo on top.
- **Fulfils:** FR-01 to FR-05, FR-08.

### Cashflow

- **Responsibility:** home screen with in, out and net for the chosen period, and the category breakdown.
- **Fulfils:** FR-09, FR-10.

### Accounts

- **Responsibility:** account list, balances, opening balances, crypto value updates.
- **Fulfils:** FR-11, FR-12.

### Planning

- **Responsibility:** budgets, recurring rules and their due occurrences, savings goals, reminders.
- **Fulfils:** FR-13 to FR-15.

### Receipts

- **Responsibility:** take or pick a photo, crop and compress it, keep the queue, attach results to entries.
- **Fulfils:** FR-06.

### Assistant

- **Responsibility:** chat and quick list. Shows answers and sends drafts to the review screen.
- **Fulfils:** FR-07, FR-16, FR-17.

### Backup

- **Responsibility:** create and restore the encrypted backup file, send it to the owner's Google Drive on a schedule if asked, and remind the owner when the last one is old.
- **Fulfils:** FR-20.

### Planned folder structure

```text
lib/
  app/          router, theme, app start
  core/
    db/         Drift tables, migrations, key handling
    money/      amounts, currencies, periods
    ai/         AI gateway, schemas, functions offered to the model
    firebase.dart  identifiers of the app at Firebase, for AI
    data/       repositories
  features/
    access/  entries/  cashflow/  accounts/
    planning/  receipts/  assistant/  backup/
  l10n/         French and English texts
```

## 5.2 Level 2

### White Box: data model

```mermaid
erDiagram
    ACCOUNT ||--o{ ENTRY : "paid from"
    ACCOUNT |o--o{ ENTRY : "transferred to"
    ENTRY ||--o{ ENTRY_SPLIT : "divided into"
    CATEGORY ||--o{ ENTRY_SPLIT : "classifies"
    CATEGORY ||--o{ BUDGET : "limited by"
    RECEIPT |o--o| ENTRY : "documents"
    ACCOUNT ||--o{ RECURRING_RULE : "used by"
    CATEGORY ||--o{ RECURRING_RULE : "classifies"
    RECURRING_RULE ||--o{ OCCURRENCE : "produces"
    OCCURRENCE |o--o| ENTRY : "confirmed as"
    SAVINGS_GOAL ||--o{ GOAL_MOVEMENT : "funded by"
    ENTRY |o--o| ENTRY : "fee of transfer"

    ACCOUNT {
        text id PK
        text name
        text kind "cash, mobile_money, bank, crypto"
        int opening_balance "FCFA"
        date opened_on
        bool archived
    }
    ENTRY {
        text id PK
        text kind "expense, income, transfer, revaluation"
        text account_id FK
        text to_account_id FK "transfers only"
        text fee_of_id FK "transfer fees only"
        int amount "FCFA"
        int original_amount "foreign entries only"
        text original_currency
        int rate_micros "FCFA per major unit, x 1 000 000"
        date occurred_on
        text merchant
        text note
        text source "manual, receipt, quick_list, chat, recurring"
    }
    ENTRY_SPLIT {
        text id PK
        text entry_id FK
        text category_id FK
        int amount "FCFA"
    }
    CATEGORY {
        text id PK
        text name
        text kind "expense, income"
        text icon
        bool archived
    }
    BUDGET {
        text id PK
        text category_id FK
        date from_month "first day, applies until replaced"
        int monthly_limit "FCFA for one period, 0: no budget"
        text period "week, month, quarter, halfYear, year"
        int spent_before "FCFA, first period only"
    }
    RECURRING_RULE {
        text id PK
        text kind "expense, income"
        text label
        text account_id FK
        text category_id FK
        int amount "FCFA"
        text frequency "weekly, monthly, yearly"
        date starts_on "first due date, also gives the day"
    }
    OCCURRENCE {
        text id PK
        text rule_id FK
        date due_on "unique with rule_id"
        text status "pending, confirmed, skipped"
        text entry_id FK
    }
    SAVINGS_GOAL {
        text id PK
        text name
        int target_amount "FCFA"
        date target_date
    }
    GOAL_MOVEMENT {
        text id PK
        text goal_id FK
        int amount "positive or negative"
        date moved_on
    }
    RECEIPT {
        text id PK
        blob image "compressed"
        text status "queued, ready, applied, failed"
        text entry_id FK
        text draft_json
        int attempts
    }
```

Notes:

- Every table also has `created_at`, `updated_at` and `deleted_at` (see [ADR-09](#adr-09-ready-for-sync-without-building-it)).
- Every expense and income has at least one split, even when it has a single category. Category totals then always come from one table, with one query. An entry saved without a category gets one split in "À classer" (to sort), a built-in category that can be renamed but not archived. There is one for expenses and one for income.
- All accounts are held in FCFA. A foreign currency exists only on an entry.
- Deleting a receipt erases its photo and draft for good. Only the empty record stays, marked as deleted. The photo of a deleted entry is erased at the next unlock, when the deletion can no longer be undone.
- One budget runs at a time per category. A change adds a row that starts today and applies to the whole period under way, so past periods keep theirs. Removing it adds a limit of zero. Two columns keep the name they had when every budget was monthly.
- `spent_before` is an amount, typed or taken from the entries since a day the owner picks. It counts once, in the period that holds the first day of the row. It does not follow later corrections of those entries, and changes neither Cashflow nor the earlier period.
- `amount` is always positive, except for a revaluation, where it is signed. The kind of entry gives the direction.
- A small settings table keeps the last used account, the last rate per currency, the last backup date, the Google user ID and email used for Drive, the chosen language, whether budget alerts are off, what each budget had reached in its period at the last check, the order of the categories, and whether the AI notice was accepted. The Google account and the agreement to the AI stay on the phone: a backup does not contain them.

### White Box: AI gateway

The gateway checks the owner's agreement itself, on every request, before it starts Firebase or App Check. It uses a Firebase app of its own: the AI package adds the identity of the signed-in person to the default one, and Google has no need of it here. The model is `gemini-3.5-flash-lite`.

| Task | Input | Output |
|---|---|---|
| Read receipt | One compressed photo, category names | Merchant, date, total, currency, category, and each line with its amount and category. The app adds the lines up into one draft |
| Read quick list | The typed text, category and account names, today's date | A list of drafts |
| Chat, first request | The message, up to four earlier turns without their figures, category names, useful dates | Functions to run (three at most), or the sign that the message holds entries, or a refusal, or a text |
| Chat, second request | The question and the totals of these functions | The answer in words |
| Chat, second request for entries | The same as for the quick list, with this message only | A list of drafts |

The chat asks for the functions as JSON with a fixed format, like the other two tasks, and not with the function calling of the AI package. So everything that leaves the phone passes through one place and can be read in a test, and a message costs two requests at most.

Functions the model may request during a chat. Each one is read-only:

| Function | Returns |
|---|---|
| `getCashflow(period)` | In, out and net |
| `getCategoryTotals(period, category?)` | Totals per category |
| `getAccountBalances()` | Name and balance per account |
| `getBudgetStatus(month, category?)` | Period, limit, used and left per category: the budgets of today, or those at the end of a past month |
| `getGoalProgress()` | Target, set aside, left and suggested monthly amount per goal |

A period is a day, a week, a month or a year that has already started. An unknown function, a wrong argument, or one that the function does not take refuses the whole request: today's balance must not pass for last month's.

Entries are not a function. The model only says that the message holds some (`entries: true`), and it gives none itself. The quick list then reads the message with its own instruction and its own checks, and the drafts go to the review screen. This sign together with a function is refused.

There is no function that saves, edits or deletes. The model cannot change data even if it is tricked into trying.

---

# 6. Runtime View

## 6.1 Quick add while locked

```mermaid
sequenceDiagram
    actor O as Owner
    participant A as Access
    participant Q as Quick add
    participant R as Entry repository
    participant D as Encrypted database

    O->>A: Opens the app
    A->>Q: Locked, so show quick add and an Unlock button
    Q->>R: Get account and category names
    R->>D: Read names only
    D-->>Q: Names, last used account
    O->>Q: Amount, optional note and category, Save
    Q->>R: addExpense
    R->>R: Check amount and splits
    R->>D: Save entry and split in one transaction
    D-->>Q: Saved
    Q-->>O: Confirmation, no balance shown
```

- **First screen:** locked, the app shows quick add and an Unlock button. Unlocking leads to Cashflow, the home screen.
- While locked, the only actions are adding a manual expense and unlocking. Receipts, chat, editing and all figures need an unlock.
- The confirmation is shown only after the database has saved the entry.

## 6.2 Receipt, online and offline

```mermaid
sequenceDiagram
    actor O as Owner
    participant C as Receipts
    participant G as AI gateway
    participant F as Firebase AI Logic
    participant V as Review screen
    participant R as Repository

    O->>C: Takes a photo, crops if needed
    C->>R: Store compressed photo, status queued
    alt Online
        C->>G: Read receipt
        G->>F: Photo and category names
        F-->>G: Structured result
        G->>G: Check format, amounts, date
        G-->>C: Valid draft
        C->>R: Status ready
        C->>V: Show draft beside the photo
        O->>V: Corrects and saves
        V->>R: Save entry, status applied
    else Offline
        C-->>O: Kept for later. Type the amount now?
        opt Owner types it
            O->>R: Save entry, linked to the receipt
        end
        Note over C,F: App unlocked and online again
        C->>G: Read queued receipt
        G->>F: Photo and category names
        F-->>G: Structured result
        G-->>C: Valid draft, status ready
        O->>V: Reviews
        V->>R: Update the linked entry, or create one if none exists
    end
```

```mermaid
stateDiagram-v2
    [*] --> queued: photo stored
    queued --> ready: draft received and valid
    queued --> failed: unreadable, or 3 attempts used
    failed --> queued: owner retries
    ready --> applied: owner saves
    failed --> applied: owner types it by hand
    queued --> applied: typed by hand with the AI off, or kept as typed
    applied --> [*]
```

- The photo is stored as soon as the owner presses "Utiliser cette photo", before anything is read. From then on, a lock or a closed app loses nothing. On the crop page before that, the photo is only in memory, and a lock drops it.
- Waiting receipts are read one at a time, the least tried first, then the newest: at an unlock, when the app comes back to the front, when their list opens, and one minute after a missing connection. The lock only closes on return, so the app also checks that it is not hidden, just before each request.
- A failure of Google counts as one attempt and stops the round, so that one outage does not use up every receipt. A photo that cannot be read fails at once, and the next one is tried.
- The answer is kept as it came, once checked, and is checked again when it is shown. It never changes a receipt that was saved or erased in the meantime.
- When the owner had already typed the expense, the amount and the date come from the receipt, and the amount typed is recalled. The account, the note, the shop, the splits and a category already chosen stay. "Garder ma saisie" closes the receipt without changing the entry.
- With the AI off, saving by hand closes the receipt. Otherwise an expense typed before the answer leaves the receipt in the queue.
- A receipt whose entry was deleted leaves the queue, and comes back if the deletion is undone.
- The photo is drawn again before anything else, so nothing hidden in the file (place, date, phone) can follow. It holds at most 2 million points, about 200 KB. The unprotected copy made by the camera or the photo picker is deleted as soon as it is read, and again at each start.
- Amounts come as texts, never as decimal numbers. The lines are proposed as splits only when every one is read, they add up exactly to the total, and the currency is FCFA. Otherwise the total stays whole, and the app says so.
- A total or a date that is not sure stays empty, and saving waits for it. Without an answer from the AI, the same form is filled in by hand and keeps the photo.
- Running out of the free quota or losing the connection does not count as an attempt. The receipt simply stays queued.
- The link between receipt and entry is what prevents duplicates.

## 6.3 Quick list

1. The owner types "Lunch 2500, taxi 1500, Wave".
2. The gateway sends the text with the category and account names, and today's date with the seven days before it. The text travels as data, apart from the instruction. "To sort", archived items and crypto accounts are left out.
3. The result is checked and shown as two drafts on the review screen. Nothing is saved yet.
4. The owner corrects them, unticks what they do not want, and saves. All accepted drafts are saved in one transaction.

What the checks do with each field:

| Field | Not in the text | Wrong or doubtful |
|---|---|---|
| Amount | Empty | Empty: negative, zero, decimal, too large, or in another currency |
| Date | Today | Empty: impossible, in the future, or more than six months ago |
| Account | The last account used | Empty: not one of the owner's accounts, or two with the same name |
| Category | "To sort", with a message | "To sort", with a message |
| Expense or income | Empty | Empty. A withdrawal or a transfer between two accounts is added with the + button |

An empty amount, date, account or kind must be filled in, or the draft unticked, before anything can be saved. The category may stay "To sort".

Some mistakes cannot be seen by the checks, such as "3 cafés à 500" read as 500. The instruction asks the AI to leave these empty, and the owner's review is the last guard.

If the phone is offline, the text stays in the field and the app says that this feature needs a connection. Manual entry still works.

## 6.4 Question in the chat

```mermaid
sequenceDiagram
    actor O as Owner
    participant S as Assistant
    participant G as AI gateway
    participant F as Firebase AI Logic
    participant R as Repositories

    O->>S: How much did I spend on transport this month?
    S->>G: Question
    G->>F: Question and list of functions
    F-->>G: Run getCategoryTotals(this month, Transport)
    G->>G: Check the function name and arguments
    G->>R: Calculate the total
    R-->>G: 54 000 FCFA
    G->>F: This total only
    F-->>G: Answer in words
    G-->>S: Answer and the figures used
    S-->>O: Answer, with the app's own figure shown beside it
```

The figure beside the answer comes straight from the database. If the model misquotes it, the owner sees the difference.

- An earlier answer that held figures is not sent back. The question and its functions are, so "and last month?" is understood, and the model has to ask for the figures again.
- A question about investing, or a request to change something, only gets a signal from the model. The app then shows its own sentence.
- The answer comes in the language of the app, like the figures under it, whatever the language of the question.
- A message that tells what was spent or received, such as "Café 1000, parking 500", is read like a quick list ([6.3](#63-quick-list)). The chat says how many entries it prepared, and a button opens the review screen. Nothing is saved before Save. Once they are saved, the button is gone, so the same entries cannot be saved twice from it.
- What was prepared is not sent again with the next message, only the text the owner typed and the fact that it was a list. A correction such as "plutôt 1500" is declined, because it would add a second entry: the owner corrects the draft or the entry.
- An answer without a function has no figure beside it. If it holds an amount that the owner did not type, it is refused.
- If the app locks between the two requests, nothing is read and nothing more is sent.

## 6.5 Recurring entries

1. After each unlock, when the open app comes back to the front, and when a rule is saved, the app creates the missing occurrences up to today for each active rule. Nothing is generated while it is locked.
2. The pair (rule, due date) is unique, so unlocking twice never creates a duplicate.
3. A rule set for the 29th, 30th or 31st falls on the last day of shorter months. The original day is kept for the following months, because each due date is counted from the first one, never from the one before.
4. Each occurrence waits as **pending**. It affects no balance until the owner confirms it, possibly with a different amount or date, or skips it. Both can be undone right after.
   The first due date is never in the past. Moving the next date or changing the frequency starts the count again from there. Deleting a rule stops it: what was waiting goes too, confirmed entries stay.
5. Reminders are scheduled on the phone for the day before each due date, around 9 am. They show the label and the date, never the amount. Those of the coming year, 60 days at most, are prepared at once, so they still come if Calpay stays closed. Due dates on the same day share one reminder.
   They are made again after each unlock and each change of a rule, and removed by an erase or a restore. Android sets them again after a restart. Android's permission is asked once, when there is something to remind of. An iPhone drops what was prepared before its yes, so they are made again right after the answer. Exact alarms are not used: they need one more permission, so Android may show a reminder up to an hour late. Opened during that hour, Calpay shows it itself instead of losing it.

## 6.6 Backup and restore

```mermaid
sequenceDiagram
    actor O as Owner
    participant B as Backup
    participant D as Encrypted database
    participant P as Android file picker

    O->>B: Create backup, types a password twice
    B->>D: Make a consistent copy
    B->>B: Encrypt the copy with the password
    B->>B: Reopen the copy and check it
    B->>P: Save the file where the owner chooses
    P-->>O: Backup saved

    Note over O,P: Later, on a new phone
    O->>B: Restore, picks the file, types the password
    B->>B: Open a temporary copy and check version and integrity
    alt File and password are valid
        B->>B: Encrypt with this phone's key, upgrade, link to the Google account
        B->>D: Close the database, then replace it with one rename
        B-->>O: Restored, reopened and locked
    else Wrong password or damaged file
        B-->>O: Clear error, current data untouched
    end
```

A forgotten password cannot be recovered. The app says so before creating the file.

- **Stopped halfway.** The phone's key never changes and the last step is a single rename, so there is always one complete database: the old one or the new one. Working files are encrypted, and removed after each use and at the next start.
- **Where it is offered.** In Settings, on the first launch, and on the page shown when the phone's key is lost. In that last case the Google account is unknown: automatic backup asks for it when it is turned on again.
- **Refused files.** A wrong password and a file that is not a backup look the same, so they share one message. A damaged file and a file from a newer version each have their own.
- **Reminder.** Shown on the Cashflow page when the last backup is over 30 days old, or when there is none 30 days after the first account was created. Also when an automatic backup is more than 7 days late.

**Automatic backup to Google Drive**

- **Turned on in Settings:** every day, 7 days or 30 days. The owner types the password twice, chooses a Google account the first time, gives Google their agreement, and a first backup is sent. Neither the schedule nor the account is kept until that one has arrived.
- **When it is sent:** at an unlock, or when the app comes back to the front unlocked, if one is due and there is internet. There is no background work: if Calpay is not opened, nothing leaves, but then nothing has changed either.
- **Where:** in a "Calpay" folder of the linked account, as ordinary files. They are restored like any other backup, through Android's file picker.
- **How many:** the last 5 sent by this phone. Older ones go to the bin of the Drive, where Google keeps them for 30 days. Only files whose ID this phone has kept are touched.
- **When it fails:** Settings says why (offline, access refused, Drive full) with a button to try again. No date changes, and it is tried again at the next unlock. Google's own screen never shows at an unlock, only when the owner touches a button.
- **After a restore on the same phone** the schedule goes on. On a new phone it has to be turned on again.

## 6.7 First launch and Google account

1. **First launch:** creation of the database key, a welcome page, first accounts with their balances, then the notice on what AI features send. No account and no internet are needed. Stopped before the accounts are saved, it starts again. Four accounts are proposed (cash, Orange Money, Wave, bank): the owner removes those that do not exist and adds others. An amount left empty is 0.
2. **Every later launch:** locked. Google and Firebase are never started at launch.
3. **Google account:** asked when automatic backup is turned on, and at no other time. It only says whose Drive receives the files.
4. **Unlinking,** in Settings: automatic backup stops, its password is erased and the account is forgotten. The app stays open and the data does not move. Files already sent stay in the Drive. To use another account, unlink, then turn the backup on again.
5. **Someone signed out in version 16 or before** finds their data behind the phone's lock after the update. The old account is not used without being asked again.
6. **Erase:** the database closes, its file is removed, then its key, and the app starts again as on first launch. The key goes last: stopped halfway, the phone keeps a key that opens nothing, never data that nothing opens. Files saved elsewhere are not removed. Account records that versions up to 16 created in Firebase are not either.

---

# 7. Deployment View

## 7.1 Infrastructure Level 1

```mermaid
flowchart TB
    subgraph dev["Developer's Mac"]
        src["Git repository"]
        build["Flutter build"]
        src --> build
    end
    subgraph device["Owner's Android phone"]
        apk["Calpay app"]
        sandbox[("Private app storage<br/>encrypted database")]
        keystore["Android Keystore"]
        apk --- sandbox
        apk --- keystore
    end
    subgraph fb["Firebase project for Calpay, Spark plan"]
        fauth["Authentication"]
        fcheck["App Check"]
        fai["AI Logic"]
    end
    gemini["Gemini Developer API, free tier"]

    build -->|"install"| apk
    apk -->|HTTPS| fauth
    apk -->|HTTPS| fcheck
    apk -->|HTTPS| fai
    fai --> gemini
```

**Motivation.** There is no server to run or pay for. Everything the owner depends on daily is on the phone. Firebase is needed only for AI.

**Quality and performance features.** Recording, viewing and planning work with no network. If Firebase is unavailable, only AI stops working.

**Mapping of building blocks**

| Building block | Runs on |
|---|---|
| All features, repositories, money rules | Phone |
| Database and receipt photos | Phone, private app storage |
| Database key | Phone, Android Keystore or iPhone Keychain |
| AI gateway | Phone, calling Firebase AI Logic |

## 7.2 Infrastructure Level 2

### Build variants

| | Debug | Release |
|---|---|---|
| Data | Invented data only | Owner's real data |
| App ID | Separate, so both can be installed side by side | Final app ID |
| App Check | Debug provider | Play Integrity |
| Signing | Debug key | Release key, stored outside the repository |

### App Check while the app is not on Google Play

By default, App Check accepts only apps recognised by Google Play. For an app installed directly, Firebase's documented settings are: `PLAY_RECOGNIZED` not required, `LICENSED` not required, and minimum level "Device integrity". These must be tightened when the app moves to Google Play.

### Updates of the installed app

Calpay is not on a store, so GitHub builds and publishes it (`.github/workflows/release.yml`, [ADR-11](#adr-11-updates-published-by-github)).

1. Each push to `main` is analysed and tested, except the contrast of texts on the main pages: Linux draws letters too thin to measure it, so run `flutter test` on the Mac before a push. When `pubspec.yaml` holds a version that has no release yet, the APK is built, signed, checked against the known certificate, and published under a tag such as `v0.1.0-19`.
2. When the settings page opens, Calpay asks GitHub for the last tag. It compares the build numbers, and shows the new version if there is one. Offline or refused, it shows nothing.
3. The owner touches it: the browser downloads the APK and Android installs it. Calpay has no permission to install apps itself. Android refuses a file signed with another key.

GitHub sees the address of the connection, and nothing about the owner's data. There is nothing of this on iPhone, which installs no app this way.

### Moving to public release

These are conditions, not options:

1. Gemini moves to the paid tier, with a budget alert and a spending cap.
2. The model name moves to Firebase Remote Config, so a retired model can be replaced without an app update.
3. App Check settings are tightened for Google Play.
4. Onboarding, privacy policy and account deletion are added.
5. The build for Google Play goes without the update from GitHub, which the store forbids.

## 7.3 iPhone

The same code runs on iPhone, from iOS 15. What differs:

| | Android | iPhone |
|---|---|---|
| Database key | Keystore | Keychain, on this iPhone only: never in iCloud nor on another iPhone |
| Copies made by the phone | Turned off | The data folder is left out of iCloud and computer backups |
| App removed | Data and key are gone | Data is gone, the Keychain keeps the key. It opens nothing. A new installation uses it again, and first erases the kept password of automatic backups |
| Unlock | Fingerprint, face or PIN | Face ID, Touch ID or passcode |
| AI | Firebase AI Logic | Not yet: nothing about it is shown. A receipt photo is kept with the expense, which is filled in by hand |
| Automatic backup to Drive | Yes | Not yet: Google needs an identifier made for iPhone. Backup to a file works |

**Installation.** Directly from the Mac by cable, signed by an Apple developer team, without the App Store. Such an installation stops opening when its signing profile expires, after at most a year. Installing again over it keeps the data; removing the app does not.

---

# 8. Cross-cutting Concepts

## 8.1 Money rules

1. An amount is a whole number in the smallest unit of its currency. FCFA has no decimals, so 2 500 FCFA is stored as `2500`. 12.50 euros is stored as `1250`. Decimal number types are never used for money.
2. A foreign entry keeps three things: the original amount, the rate, and the FCFA value fixed when it was entered. A later rate change never alters past entries.
3. The rate is the FCFA value of one major unit (one euro, not one cent), multiplied by 1 000 000. The formula is `FCFA = original_amount × rate_micros ÷ (1 000 000 × 10^decimals)`, where `decimals` is the number of decimals of the foreign currency. Example: 12.50 euros at 655.957 is `1250 × 655957000 ÷ (1 000 000 × 100)` = 8 199.46, stored as `8199`. The result is rounded to the nearest franc, halves away from zero. The owner can overwrite the FCFA value with what the bank really charged.
4. **Balance** = opening balance + income − expenses − transfers out + transfers in ± revaluations. It is always calculated, never stored.
5. **Cashflow** counts income and expenses only. Transfers, opening balances and crypto revaluations are excluded. An ATM withdrawal is a transfer.
6. A transfer fee is its own expense, linked to the transfer, in a built-in "Frais" (fees) category that can be renamed but not archived. Deleting the transfer deletes the fee.
7. The splits of an entry must add up exactly to its amount. The repository checks this in the same transaction that saves the entry.
8. A crypto update stores the difference between the new value and the calculated balance.
9. Money put toward a goal is **set aside**: it stays in its account, is not spending, and lowers the overall amount shown as available. No more can be taken back than was set aside. Deleting a goal makes its money available again. After the purchase, the owner takes the money back or deletes the goal: the expense alone would lower the available amount twice.
10. A refund is recorded as income in a "Refunds" category.
11. An entry cannot be dated before its account was opened in Calpay, because the opening balance already includes it. The app explains this and offers to change the opening date and balance. For a transfer, this applies to both accounts.
12. An entry cannot be dated in the future. Upcoming amounts belong to recurring entries.
13. The suggested monthly amount for a goal is what is left divided by the months remaining, current month included, rounded up to the franc. In the last month and after the target date, it is all that is left.

## 8.2 Security and privacy

**What is protected, and against whom**

| Threat | Protection |
|---|---|
| Someone picks up the unlocked phone | Lock on every screen that shows data. Content is hidden in the recent apps view. The amounts of Cashflow and Accounts are hidden at each unlock, until the eye on their card is touched. |
| The database file is copied off the phone | Encrypted with a random key kept in Android Keystore. |
| The backup file is found by someone else, on Google Drive too | Encrypted with the owner's password. A minimum length is enforced. |
| Another app or script uses the AI quota | Firebase App Check. |
| A receipt or text contains instructions aimed at the AI | The model has no function that changes data. Everything passes through review. |
| **Not covered:** a rooted or infected phone, or someone who knows the phone's PIN | Accepted limit, see [ADR-04](#adr-04-the-lock-guards-the-screens-not-the-database-key). |

**Key handling rules**

- The key is random, created once, and never logged or exported.
- If a database exists but its key cannot be read, the app stops and offers a restore. It must **never** create a new key silently, because that would make the existing data unreadable.
- On opening, the app checks that the encryption library is active, and tests verify that the file cannot be read without the key. Plain SQLite silently ignores a key, so neither check may be skipped.
- Android's automatic backup is turned off for the app. It could otherwise restore a database without its key.
- With the automatic backup, the backup password is kept in Android's key storage, next to the database key, and nowhere else: not in the database, so not in a backup. It goes away when the automatic backup is turned off and when the data is erased.

**When the app locks again.** It locks when it is closed, and after some time in the background: one minute, unless the owner picks another delay in Settings (at once, 1, 5, 15 or 30 minutes). There is no "never". The choice is kept in the settings table, so it is part of a backup. Time spent in the camera, photo picker or file picker opened by Calpay does not count, so taking a receipt photo or saving a backup is never interrupted.

**Reminders.** Android shows them while Calpay is closed, so their text (the names of recurring entries and their dates) is kept outside the encrypted database, in the app's private storage, and can appear on the phone's locked screen. It never holds an amount. Touching a reminder opens the app, locked as usual.

**Phones without a screen lock.** The app cannot hide data on a phone that has no lock at all. It shows a warning and asks the owner to set one.

**Logs.** No amount, merchant, note or AI content is written to logs. Version 1 has no analytics.

## 8.3 AI guardrails

1. **Review first.** Nothing proposed by AI is saved without the owner tapping Save.
2. **Figures come from the app.** The model chooses which question to ask the database and words the answer. It is told not to calculate.
3. **Every result is checked.** It must match the expected format, amounts must be positive, dates must be plausible, and categories and accounts must exist. Anything doubtful is left empty for the owner to fill in.
4. **Least data.** Photos are cropped, compressed and stripped of location data. Chat sends totals, not entry lists.
5. **First-use notice.** Before the first request, the app explains that Google may use what is sent on the free tier, and asks for agreement. Without it, everything except AI works. Turning AI on again always shows the notice; turning it off is immediate.
6. **No investment advice.** The assistant explains the owner's own figures and declines questions about what to buy or sell.
7. **Chat is not stored.** A conversation disappears when the app closes, and also when it locks.

## 8.4 Errors and offline behaviour

- A save either succeeds completely or changes nothing, and the form keeps what was typed.
- Errors say what happened and what to do next, in the app's language.
- AI errors never block manual entry. The three cases handled are: offline, quota used up, and unusable result. Any other refusal from Google says that the AI is not answering.

## 8.5 Dates and periods

- An entry has a calendar date without a time zone, so travelling never moves it to another day.
- Weeks start on Monday. Months start on the 1st. Quarters and half-years are counted from January, and exist for budgets only.
- All period boundaries come from one place in `core/money`.

## 8.6 Look, language and accessibility

- Calm and minimal: generous space, one accent colour, large clear figures, discreet motion. The mockup will define it precisely.
- Texts live in translation files, French and English. The app follows the phone's language until another is chosen in Settings.
- Amounts use the format of the chosen language, for example `2 500 FCFA` in French.
- Income and expense are never told apart by colour alone. Text scaling and screen readers are supported.
- Every question to the owner comes in a panel from the bottom of the screen (a warning, a confirmation, a short form, a calendar), never in a centred alert. A test checks it.
- Default categories are created in the phone's language and can then be renamed.
- The header of a page stays in place while its content scrolls, with the settings at the top right. Only the pages from which the settings cannot be reached go without that button: locked, welcome and first accounts. On a phone held sideways, the header leaves its room to the field while the keyboard is open.

## 8.7 Testing

| Level | What it covers |
|---|---|
| Unit | Money rules, conversion, periods, recurring dates, checks on AI results |
| Repository | Balances, cashflow, splits and transfers against an in-memory database |
| Migration | Every database version upgraded to the latest with sample data |
| Widget | Quick add, lock, review screen |
| On device | Encryption active, backup then restore, speed of quick add |
| AI | Recorded responses for automated tests; a set of invented receipts for manual checks |

No real financial data is ever used in tests.

---

# 9. Architecture Decisions

All decisions date from 25 December 2026. "Accepted" means the owner chose it in the interview or approved it in the plan.

## ADR-01: Drift with an encrypted SQLite database

**Status:** Accepted

**Context.** The app needs linked records, totals by period and category, safe saves and upgrades. Hive, already familiar, would need all of that written by hand. Firestore would put the data in the cloud from day one.

**Decision.** Use Drift on SQLite with the SQLite3MultipleCiphers build, configured through the `sqlite3` package. Open it with `drift/native`, not `drift_flutter`, which still depends on the retired SQLite library packages.

**Consequences.**
- Totals are plain SQL, and constraints live in the database.
- Drift is new to the developer, so the first build task should be a small end-to-end slice.
- Every table change needs a migration and a test.

## ADR-02: Riverpod, and few layers

**Status:** Accepted

**Context.** The owner chose to try Riverpod instead of the familiar Bloc with get_it.

**Decision.** Riverpod handles both state and dependency injection. GoRouter handles navigation. Features call repositories directly. Repositories are plain classes; an interface is added only when a second implementation exists.

**Consequences.** Fewer files per feature, and database queries can update screens live. The learning curve is a risk ([R-07](#111-risks)). Bloc and get_it must not be mixed in.

## ADR-03: Money rules

**Status:** Accepted

**Context.** Balances must be right to the franc. This is the second quality goal, and these rules cost no time at entry.

**Decision.** Whole-number amounts, FCFA value fixed at entry, calculated balances, and transfers kept out of cashflow. Full rules in [8.1](#81-money-rules).

**Consequences.** A balance can never disagree with its entries. Calculating it each time is fast enough for one person's data. If it ever becomes slow, monthly snapshots can be added.

## ADR-04: The lock guards the screens, not the database key

**Status:** Accepted

**Context.** The owner wants to add an expense without unlocking. The app must therefore open the database before any fingerprint check, so the key cannot depend on the fingerprint.

**Decision.** The key is kept in Android Keystore and is available to the app when it runs. The fingerprint, face or screen lock controls which screens can be reached. While locked, the app reads only account and category names.

**Consequences.** Quick add is fast. The protection is strong against a copied file and against someone holding the phone. It does not protect against a rooted phone. A separate inbox for locked entries, with a fingerprint-bound key for the rest, would be stricter but more complex. It can be reconsidered before public release.

## ADR-05: Password-protected backup file

**Status:** Accepted. The method was tried on the Mac, the Android emulator and the owner's phone in task004, then built in task019.

**Context.** Data exists only on the phone. The phone's key cannot leave it, so a backup must not depend on that key.

**Decision.** The backup is a full copy of the database, re-encrypted with the owner's password. The intended method is SQLite's own copy command followed by the encryption library's key change, so no custom encryption is written.

**Consequences.** One file holds everything, photos included. A forgotten password means an unusable backup.

**Added on 28 December 2026, at the owner's request.** Automatic backups go to Google Drive. For that the password is kept on the phone, which the first version avoided. Someone who can read Android's key storage could already read the database, so little is lost. The owner accepted it.

**File format.** A database encrypted by SQLite3MultipleCiphers (ChaCha20) with the owner's password, hashed 600 000 times to slow down guessing. That number is part of the format: changing it makes existing backups unreadable. The linked Google ID is not copied into the file.

**Trial result (task004).** With 10 000 records and 50 photos of 200 KB (a 10 MB file), `VACUUM INTO` followed by `PRAGMA rekey` works in both directions: phone key to password, then password to another phone's key. Records and photos are identical, a wrong password and the old key are refused, a damaged file is noticed, and the copy is encrypted from the start. Each step took less than half a second, on the emulator and on the owner's phone.

## ADR-06: Receipt photos inside the database, with a simple queue

**Status:** Accepted

**Context.** Photos need the same encryption and backup as the rest. Offline receipts must be read later without creating duplicates.

**Decision.** Store the compressed photo in the database. The queue is a status on the receipt. It is processed only while the app is unlocked and online, so nothing is sent to the AI from a locked app. A result updates the linked entry if there is one.

**Consequences.** One encryption, one backup, no background worker. The database grows with photos: at about 200 KB each, 1 000 receipts add about 200 MB. If that becomes a problem, photos can move to separately encrypted files.

## ADR-07: AI proposes, the app decides

**Status:** Accepted

**Context.** Language models make mistakes with figures, and receipts can contain any text. Google also retires models regularly.

**Decision.** The model returns structured drafts, or asks for read-only functions. The app calculates and the owner approves. The model name is one constant in the AI gateway, always a stable version.

**Consequences.** AI errors cost a correction, not a wrong balance. The model is picked when the feature is built, from those offered on the free tier at that time. A retired model needs an app update until Remote Config is added ([7.2](#72-infrastructure-level-2)).

## ADR-08: Recurring entries generated after unlock

**Status:** Accepted

**Context.** Android limits background work, and a wrong automatic entry would damage trust in the balance.

**Decision.** Create the missing occurrences after each unlock, with a unique (rule, due date) pair. Each one waits for confirmation.

**Consequences.** No background service and no duplicates. If the app stays closed for a month, all missed occurrences appear at the next unlock.

## ADR-09: Ready for sync, without building it

**Status:** Accepted

**Context.** Online storage will come later, with Firebase or a real server. Which one is not decided.

**Decision.** Records use random unique IDs, creation and modification dates, and a deletion date instead of real deletion. Repositories are the only way to the data. There is no sync engine, queue or server code now.

**Consequences.** Very little cost today. Later sync replaces or extends the repositories, not the screens. Queries must always leave out deleted records, so this is handled once, in the repositories. Receipts are the exception to keeping content: deleting one erases the photo and draft at once, so they do not linger in the database or in later backups. Backups made earlier still contain them.

## ADR-10: Google account optional

**Status:** Accepted on 28 December 2026. Replaces "Google sign-in only, once".

**Context.** A Google sign-in was required at first launch, to have an account in place for a later sync. It protected nothing: the data is on the phone, behind the phone's own lock. Before Calpay is given to other people, an account they do not need is one more thing to explain, and Apple asks that an app without account features works without a sign-in.

**Decision.** No account to use the app. Google is asked only to send backups to the owner's Drive. Firebase Authentication is removed: nothing used its session.

**Consequences.** The first launch works offline, and Calpay creates no account on its side. Data is no longer tied to one Google account, so a future sync will have to ask for one.

## ADR-11: Updates published by GitHub

**Status:** Accepted on 28 December 2026.

**Context.** Each new version was installed by cable from the Mac.

**Decision.** GitHub signs and publishes every new version pushed to `main` once the tests pass, without another approval: the owner chose this over approving each version, and over signing on the Mac only. The signing key is copied into the encrypted secrets of an environment that only `main` can use. The owner sends it, with `tool/send_key_to_github.sh`.

**Consequences.** A push with a new version number is a release. Whoever takes over the GitHub account, or can push to `main`, can sign an update that reads the data of whoever installs it (R-10). The workflow uses one outside action, named by its content.

---

# 10. Quality Requirements

## 10.1 Quality Requirements Overview

| Category | Requirements |
|---|---|
| Speed of entry | QS-06 to QS-08 |
| Correct and never lost | QS-01 to QS-05 |
| Privacy and security | QS-09 to QS-12 |
| Easy to extend | QS-13, QS-14 |
| Usability | QS-15 |

## 10.2 Quality Scenarios

Target figures other than the 5 seconds in QS-06 were proposed by the author and accepted by the owner. The reference device is the owner's phone.

| ID | Situation | Expected result |
|---|---|---|
| QS-01 | 10 000 random entries, transfers, fees and splits are created, edited and deleted | Every balance equals an independent recalculation, to the franc |
| QS-02 | The app is killed while an entry is being saved | On reopening, the entry is either complete or absent, never partial |
| QS-03 | The app is updated from any earlier database version | All entries are present and all balances unchanged |
| QS-04 | A backup is restored on a second phone with the right password | Same number of records, same balances, photos readable |
| QS-05 | A restore fails (wrong password, damaged file) | Current data is untouched |
| QS-06 | The owner opens the app and records a cash expense | Saved in about 5 seconds, without unlocking |
| QS-07 | The app is opened after being fully closed | The amount can be typed within 2 seconds |
| QS-08 | The home screen opens with 10 000 entries stored | Month view displayed in under 1 second |
| QS-09 | The database file is copied to a computer | It cannot be opened without the key |
| QS-10 | The app is locked and someone explores it | No balance, entry, receipt or chat can be reached or seen in recent apps |
| QS-11 | Any AI request is inspected during a test | It contains only what [3.1](#31-business-context) allows for that feature |
| QS-12 | AI returns a wrong, incomplete or malicious result | Nothing is saved without review, and existing data is unchanged |
| QS-13 | Online sync is added later | Screens keep the same repository calls; no feature is rewritten |
| QS-14 | The AI model is replaced | One value changes |
| QS-15 | The phone has no connection for a week | Recording, viewing and planning work normally; receipts wait in the queue |

---

# 11. Risks and Technical Debts

## 11.1 Risks

| ID | Risk | Impact | Response |
|---|---|---|---|
| R-01 | **Gemini's free tier lets Google use, and people review, what the app sends.** This conflicts with the "only what is needed" privacy choice. | Real receipts and spending totals may be seen by others | **Accepted by the owner** for personal use. Notice before the first request, least data sent. The paid tier is mandatory before anyone else uses Calpay. |
| R-02 | The phone is lost before a backup exists | All data lost | Backup is built early. Reminder when the last backup is over 30 days old. Automatic backup to Google Drive, if turned on. |
| R-03 | The backup password is forgotten | Backup unusable | Clear warning, password typed twice |
| R-04 | The database key becomes unreadable after a phone problem | Data unreadable | Never replace the key silently; restore from backup |
| R-05 | The backup method does not work as expected with the encryption library | ADR-05 must change | Short trial among the first build tasks |
| R-06 | Free quotas or available models change | AI features stop for a time | Manual entry always works; receipts stay queued; model name easy to change |
| R-07 | Riverpod and Drift are both new to the developer | Slower start | Begin with one complete slice: add an expense and see it in cashflow |
| R-08 | Receipts are badly printed, handwritten or in mixed languages | Wrong drafts, lost trust | Review screen with the photo beside the draft; test with varied invented receipts |
| R-09 | Someone holding the phone adds false entries while the app is locked | Small nuisance | Accepted; entries can be deleted after unlocking |
| R-10 | Someone takes over the GitHub account and publishes a false update | The data of whoever installs it can be read | **Accepted by the owner.** Two-factor sign-in on GitHub, key given to `main` only, nothing installs without the owner's touch |
| R-11 | The releases are public: someone else installs Calpay and uses its free AI | Shared quota, and their content read by Google under the owner's project | The notice comes before the first request, and nothing can be billed. The conditions of [section 7.2](#moving-to-public-release) still hold before Calpay is offered to anyone |

## 11.2 Technical debts accepted from the start

| Debt | Why now | When to pay it back |
|---|---|---|
| Model name is a constant in the code | One user, easy to update | Before public release |
| Photos stored in the database | Simplest secure option | If the database or backups become too large |
| Receipt queue runs only while the app is unlocked | No background worker to maintain | If waiting receipts annoy the owner |
| No crash reporting | Privacy, single user | Before public release |

## 11.3 Reviewed assumptions

Reviewed by the owner on 25 December 2026. The first one was changed, the others were confirmed as proposed.

| # | Decision | Where |
|---|---|---|
| 1 | **Changed.** Quality order: speed, correct and never lost, privacy, extensibility (correctness was proposed first) | [1.2](#12-quality-goals) |
| 2 | Exchange rates are typed by hand, with the last one remembered | [5.2](#52-level-2) |
| 3 | Weeks start on Monday | [8.5](#85-dates-and-periods) |
| 4 | Recurring entries wait for confirmation | [6.5](#65-recurring-entries) |
| 5 | Money for a goal is set aside, not counted as spending | [8.1](#81-money-rules) |
| 6 | Receipt photos are kept until the owner deletes them | [ADR-06](#adr-06-receipt-photos-inside-the-database-with-a-simple-queue) |
| 7 | A starter list of categories is provided and can be edited | [8.6](#86-look-language-and-accessibility) |
| 8 | Refunds are recorded as income in their own category | [8.1](#81-money-rules) |
| 9 | Chat conversations are not stored | [8.3](#83-ai-guardrails) |
| 10 | Budget warning at 80% and at 100% | FR-13 |
| 11 | Backup reminder after 30 days, or when an automatic one is 7 days late | [R-02](#111-risks) |
| 12 | Speed targets in QS-07 and QS-08 | [10.2](#102-quality-scenarios) |
| 13 | Locked, the app opens on quick add; unlocking leads to Cashflow | [6.1](#61-quick-add-while-locked) |
| 14 | The app locks again when closed or after one minute in the background; the owner can pick from 0 to 30 minutes | [8.2](#82-security-and-privacy) |

---

# 12. Glossary

| Term | Definition |
|---|---|
| Account | A place where money is held: cash, a mobile money wallet, a bank account or a crypto holding. Also called payment method. |
| Available | Total of all balances minus what is set aside for savings goals. It is one overall figure, not one per account. |
| Balance | What an account holds, calculated from its opening balance and its entries. |
| Cashflow | Income, expenses and their difference over a period. Transfers are excluded. |
| Draft | An entry proposed by AI that is not saved yet. |
| Entry | One recorded movement: expense, income, transfer or revaluation. |
| FCFA | West African CFA franc, currency code XOF, used without decimals. |
| Occurrence | One due date of a recurring rule. It becomes an entry once confirmed. |
| Quick add | The short expense form available even when the app is locked. |
| Quick list | Free text such as "Lunch 2500, taxi 1500" turned into drafts. |
| Repository | The part of the code through which features read and write data. |
| Revaluation | A change in the value of a crypto account that is neither income nor expense. |
| Set aside | Reserved for a savings goal while staying in its account. |
| Split | The part of an entry that belongs to one category. |
| Transfer | Money moved between two of the owner's accounts. |

---

# Appendix: From the interview to this document

| Interview answer | Where it is handled |
|---|---|
| For the owner first, public later | [1.3](#13-stakeholders), [7.2](#72-infrastructure-level-2) |
| Where did the money go | FR-09, FR-10 |
| Recording is tedious | FR-02, FR-06, FR-07, QS-06 |
| Hard to plan ahead | FR-13, FR-14, FR-15 |
| Cash, mobile money, bank, crypto with real balances | FR-11, ADR-03 |
| Crypto value updated by hand | FR-12 |
| FCFA main, some foreign entries | FR-03, ADR-03 |
| Budgets, recurring entries, savings goals | FR-13 to FR-15, ADR-08 |
| Works without an account | FR-18, ADR-10 |
| Quick add without unlocking | FR-02, ADR-04, QS-10 |
| Receipt photo, one entry that can be split | FR-05, FR-06 |
| Offline receipts queued | ADR-06, QS-15 |
| Chat answers questions and creates entries | FR-16, FR-17, ADR-07 |
| Always review AI results | ADR-07, QS-12 |
| Send only what is needed | [3.1](#31-business-context), QS-11 |
| Gemini free tier | R-01 |
| Speed, privacy, correctness, extensibility | [1.2](#12-quality-goals), [10](#10-quality-requirements) |
| Encrypted backup file | FR-20, ADR-05, QS-04 |
| Cashflow first, calm and minimal | FR-09, [8.6](#86-look-language-and-accessibility) |
| French and English | FR-21 |
| Android first | [2](#2-architecture-constraints), ADR-10 |
| Month starts on the 1st | [2](#2-architecture-constraints), [8.5](#85-dates-and-periods) |
| Flutter, Drift, Riverpod, Firebase AI Logic | [4](#4-solution-strategy), ADR-01, ADR-02, ADR-07 |

# Appendix: Sources

Checked on 25 December 2026.

- Drift encryption: <https://drift.simonbinder.eu/platforms/encryption/>
- Firebase AI Logic, structured output: <https://firebase.google.com/docs/ai-logic/generate-structured-output>
- Firebase AI Logic, function calling: <https://firebase.google.com/docs/ai-logic/function-calling>
- Firebase AI Logic, pricing: <https://firebase.google.com/docs/ai-logic/pricing>
- Firebase AI Logic, production checklist: <https://firebase.google.com/docs/ai-logic/production-checklist>
- App Check with Play Integrity: <https://firebase.google.com/docs/app-check/android/play-integrity-provider>
- Gemini API terms: <https://ai.google.dev/gemini-api/terms>
- Gemini API regions (Senegal is listed): <https://ai.google.dev/gemini-api/docs/available-regions>
