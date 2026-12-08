# Suffolk Student Hub — five-minute pitch

## Before the presentation

- Start the local server from the project folder:

  ```powershell
  op run --env-file=.env -- powershell -NoProfile -ExecutionPolicy Bypass -File .\server.ps1
  ```

- If presenting at `https://aws.harley.software`, also start the configured tunnel in a second PowerShell window:

  ```powershell
  cloudflared tunnel --config .\cloudflared\config.yml run aws-student-hub
  ```

- Open `http://127.0.0.1:8000/` or `https://aws.harley.software/` and sign in beforehand with an eligible Google or Microsoft account.
- Test the timetable, assignment controls, and tutor once before presenting. The tutor needs a working OpenRouter connection to produce a live AI answer. If OpenRouter fails, the app displays a labelled mock reply; explain that it is a fallback, not an AI-generated answer.
- The timetable, assignments, and attachment previews are example data. Do not enter personal or sensitive information.

## Timed script and live demo

### 0:00–0:40 — Opening

**Say:**
“Hi, I’m Harley. I’m presenting the Suffolk Student Hub, a student dashboard designed around a simple problem: it can be hard to keep track of what’s happening today, what assignments are coming up, and where to go for support. The idea is to bring those essentials together and provide a virtual tutor for general study questions.”

### 0:40–1:15 — Introduce the dashboard

**Show:** The signed-in dashboard.

**Say:**
“The dashboard is called ‘My Day’. It gives students a quick view of their agenda and upcoming work. I’ve kept the layout focused, used Suffolk New College branding, and made the main sections available from the sidebar. I’ll show how the schedule and assignment list can be explored without leaving this page.”

### 1:15–2:15 — Demo the timetable and assignments

**Do:** Select **Full timetable** to expand the rest of the week. Select **All assignments** to reveal more work. Open one example attachment preview, then check an assignment as complete.

**Say:**
“The timetable expands to show the rest of the week, so the first view stays uncluttered. Assignments can also be expanded. Here I can open an example attachment preview and mark an item complete. The completion state is saved in this browser, so it remains checked after a reload. These are sample entries and previews; they aren’t connected to a real college timetable or uploaded files.”

### 2:15–3:20 — Demo the virtual tutor

**Do:** In the tutor box, enter:

> I have coursework to do and I’m not sure where to start. How can I break it into manageable steps?

Select **Send** and show the reply.

**Say:**
“The virtual tutor is intended to help with general study planning. When OpenRouter is available, the question is sent to the selected model through the server. If the provider returns an error, the dashboard shows a clearly labelled mock study tip instead of leaving the student with a broken chat. I’ll point out which kind of reply we’re seeing. The mock is only a fallback, not a real AI answer.”

### 3:20–4:15 — Explain trust and support

**Say:**
“The chat is not a replacement for a tutor or Student Services, and the page reminds students not to share sensitive information. For personal, wellbeing, or urgent concerns, it directs students to real college support. Sign-in is designed for Google or Microsoft accounts with a verified Suffolk college email. The OpenRouter key stays on the server and is supplied through 1Password rather than exposed in the webpage.”

### 4:15–5:00 — Close

**Say:**
“This prototype demonstrates how a student hub could make a busy week easier to scan and give students a starting point when they need help organising their work. The sample timetable and assignment data would need an approved college data connection before they could show a student’s real information. My next step would be to test the complete sign-in and tutor flow with the intended college setup, then gather student feedback. Thank you.”

## Demo recovery

- **Tutor shows a mock reply:** Explain that OpenRouter was unavailable and the fallback is deliberately labelled. Do not present it as a live AI response.
- **Tutor says the local server cannot be reached:** Confirm the PowerShell server is still running and reload the page.
- **Sign-in is not ready:** Do not bypass authentication. Prepare an authenticated session before the presentation; if that is not possible, explain that the demo is blocked by setup rather than claiming sign-in worked.
