# AWS assessment

# AI Usage Log

**Name:** Harley Jones
**AI was used to aid me create this document**

### 1. How I used GitHub Copilot

| Prompt I entered | What did Copilot generate? | Did it work? | What did I check or change? How did I refine it? |
| --- | --- | --- | --- |
| README.md create a basic structure for the ai-powered webpage using the readme.md as a guide for what to create | A student dashboard structure with an agenda, assignments, support information, and a tutor area. | It gave me a useful starting point. | I reviewed the layout and refined it through later prompts. |
| now add the ability to speak to the ai virtual tutor using 1Password to keep things secure. i will be using openrouter with free models | A PowerShell chat route that keeps the OpenRouter key on the server and sends messages to the selected model. | Partly. A live provider request returned HTTP 429, so a successful live AI reply was not confirmed. | I checked the server and API responses, kept secrets out of the browser, and later added a mock fallback for provider errors. |
| div.message.error this element is telling me that the chat is unavaliable. the model and key should be functional. further debugging shows missing api routes. | Chat API handling and clearer messages for server and provider failures. | The chat route was implemented, but later checks showed OpenRouter rate limiting and server availability also needed to be distinguished. | I checked route behavior and errors rather than assuming every “unavailable” message meant the model key was wrong. |
| Use the following colourscheme for the website: primary: 00ACC1; secondary: 3F51B5; Trinary: 00897B; also make the website have sharper corners and monochrome icons with a sign-up and sign-in page using clerk integration | The requested colors, sharper styling, monochrome icons, and Clerk authentication UI. | The layout and sign-in UI were added. | I later asked to use Suffolk New College’s official branding, replacing the initial palette with the college website colors. |
| I am just using NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY and CLERK_SECRET_KEY. please ensure the application only uses these keys too. i also only support google and microsoft sign in for @suffolk.ac.uk and @gapps.suffolk.ac.uk email domains. link accounts from these domains to the same one and use the first part of email as username with an optional display name. Fix open router failing to fetch too. | Clerk session verification and profile checks, Suffolk email/provider restrictions, and server-side OpenRouter error handling. | The implementation was updated for the two Clerk keys and the requested account rules. Live OAuth and a successful OpenRouter answer were not confirmed. | I kept access checks on the server and documented that accounts are linked by the same verified email, not just matching usernames. |
| combine sign in and create account and when i try to sign in it loops back to this page. | A combined sign-in/sign-up flow and revised handling for account verification failures. | The UI was changed to avoid silently returning an eligible signed-in user to the sign-in page. | I added visible retry/sign-out options for verification problems; a complete real OAuth flow still needs testing. |
| second task needs to be adding the suffolk new college logo in the corner of the app and using their colour scheme from suffolk.ac.uk | Suffolk New College logo branding and the official website color palette. | The logo and colors appeared in the preview. | I checked the source branding and later fixed the server route needed to serve the SVG asset. |
| add the ability to expand timtables and assignments and check of some as complete, show examples with attachments [Pasted Image] | Expandable weekly timetable and assignments, completion checkboxes, and sample attachment previews. | The interactions worked in the browser preview. | I tested expansion, previews, and completion persistence after reload. |
| [Pasted Image] fix whitespace to the left and also make sure the logo appears where it is meant to | A full-width dashboard layout and a server route for the college logo asset. | The left gutter and blank logo placeholder were corrected in the preview. | I used the screenshot to identify the layout and missing-asset issues, then checked the logo placement. |
| Fill in this AI log [Harley Jones - AI log AWS assessment.md] | A first-person AI usage log describing prompts, changes, testing, and reflection. | It was filled in, then I noticed it did not yet list every prompt. | I kept the testing limitations explicit and expanded the prompt list in response to my later request. |
| when i get an openrouter error please just spit out a mock prompt (add this to the ai usage log) | A randomly selected mock tutor reply for failed OpenRouter requests, labelled as a mock. | The fallback is implemented for OpenRouter request failures; I have not retested it against a live provider error. | I applied it to provider failures generally, not only HTTP 429, while keeping authentication and invalid-request errors visible. |
| now create a 5 minutes pitch for this (pitch includes live demo) | A timed five-minute presentation script with dashboard, assignments, and tutor demo steps. | The script and demo sequence were created. | I included setup and recovery notes and clearly distinguished mock replies and sample data from live features. |
| to help me make the pitch run smoother please help me integrate cloudflare tunnels to get the page running on my subdomain aws.harley.software | Cloudflare Tunnel setup guidance, a hostname-specific config template, public-origin support for Clerk verification, and setup instructions. | The project changes and docs were added, but the tunnel has not been verified live; Cloudflare login, DNS, and Clerk origin setup are still required. | I kept the app bound to loopback, documented the temporary demo-only use, and excluded the active tunnel config and credentials from Git. |
| add all prompts to ai log | The prompt history, including the Cloudflare Tunnel request, is recorded in this table. | The prompt list has been updated. | I added the latest tunnel request and this follow-up without claiming that the tunnel was tested or deployed. |
| add drop shadows to it and fix openrouter 429 issues and give me a free model to use | Stronger shadows for the sign-in panel and dashboard cards, plus OpenRouter model fallbacks and a recommended free model ID. | The CSS and server fallback changes were implemented and checked. A 429 caused by the account's overall free-tier quota still cannot be bypassed; the app now shows a labelled mock tip in that case. | I verified the recommended model and free fallbacks in OpenRouter's current model list, and documented that model/provider availability can change. |

### 2. When AI got something wrong

**What went wrong?**

Copilot added the college logo as a separate SVG file but initially did not add a route for the PowerShell server to serve files from the assets folder. The logo therefore appeared as a blank placeholder in the app.

---

**How did you identify and fix it?**

I checked the browser screenshot and saw the empty logo box. I updated the server to serve the SVG at its asset path and checked the browser preview to confirm the logo loaded. I also changed the dashboard width so the sidebar no longer had a blank gutter to its left.

---

### 3. Testing my work

**How did you check that the AI-generated code worked correctly?**

I used browser previews to check the layout, timetable and assignment expanders, attachment previews, and assignment completion. I tested that a checked assignment remained checked after a reload. I also checked PowerShell syntax, parsed the logo SVG, and ran `git diff --check`.

I have tested the sign-in page using my web browser and it functioned as intended though my external API requests to OpenRouter returned HTTP 429.

---

**Did you make any changes or improvements to the generated code?**

Yes. I refined the design to match Suffolk New College using AI to scan the suffolk.ac.uk website, added server-side checks for account access, added the missing logo, and made the timetable and assignments interactive. I also changed error handling so account verification problems are shown instead of silently sending a signed-in user back to the sign-in screen.

---

### 4. Reflection

**What was the most useful thing Copilot helped you with?**

It helped me quickly structure and code my front-end with little input from me (harley). I was able to also do things that are outside my skillset which I will now be able to use in future projects I build using AI.

---

**What did you learn about the limitations of AI?**

AI can miss details and also cannot quite understand why features should work a certain way. It also doesn't understand good design. At the start it used horrible green gradients and bubbly button across the website which screamed "ai slop". AI does though have the ability to improve on itself with some clever prompting.

---

**Remember:** Be honest. We want to see how you used GitHub Copilot, checked its suggestions, identified mistakes and improved your work. Quality of AI use matters more than the number of prompts.