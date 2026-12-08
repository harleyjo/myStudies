# AWS Challenge

# The brief
Design and build a simple AI-powered web page that solves a real problem for students at Suffolk New College. Your solution should have a clear purpose, a defined target audience and at least one feature that demonstrates how AI could add value e.g, Accessing various student services, keeping track or organising homework/assignments, health and wellbeing etc. 

# Ideas

*Purpose*
Making viewing your college agenda easier, with homework deadlines and ability to quickly chat to tutors about any issues

*Target audience*
Students with Tutors providing the support

*AI value*
AI can be used to help students talk to a virtual tutor where their one is unavaliable

# Run the local prototype

The PowerShell server serves the page, verifies Clerk sessions, and sends tutor requests to OpenRouter. API keys stay on the server. Clerk configuration uses only `NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY` and `CLERK_SECRET_KEY`; the server gets its signing keys from Clerk's Backend API.

The interface uses Suffolk New College's official multicolour logo mark and website palette: pink `#F33699`, cyan `#67C6DD`, orange `#FF7F00`, yellow `#FFD900`, and green `#ABD812`, balanced with the site's grey and black neutrals ([official website](https://www.suffolk.ac.uk/)).

The sample dashboard expands to show the rest of the week's timetable and additional assignments. Assignment checkboxes save completion state in the browser's local storage. Example attachment rows open short sample previews; they demonstrate the UI and are not uploaded or connected to real files.

1. Install and sign in to the [1Password CLI](https://developer.1password.com/docs/cli/).
2. Create an OpenRouter API key and save it in a 1Password item. Recommended currently listed free model: `google/gemma-4-31b-it:free`. The server also tries `google/gemma-4-26b-a4b-it:free` and `nvidia/nemotron-3.5-lightning:free` if the selected model is unavailable or rate-limited. Free model IDs and access can change; confirm them in the [OpenRouter models list](https://openrouter.ai/models?max_price=0).
3. Create a [Clerk application](https://clerk.com/docs/js-frontend/getting-started/quickstart). Enable Google and Microsoft sign-in only, and allow the `suffolk.ac.uk` and `gapps.suffolk.ac.uk` email domains. Keep other sign-in methods disabled. Clerk links OAuth identities when they return the same verified email; different full email addresses are not merged based on matching usernames.
4. Create or update `.env` from `.env.example`. Set `OPENROUTER_API_KEY` and `CLERK_SECRET_KEY` to 1Password references, `OPENROUTER_MODEL` to your chosen model ID, and `NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY` to the Clerk publishable key. `PORT` is optional and defaults to `8000`.
5. From this folder, run:

   ```powershell
   op run --env-file=.env -- powershell -NoProfile -ExecutionPolicy Bypass -File .\server.ps1
   ```

6. Open <http://127.0.0.1:8000/> (or the port you configured). Use the combined Clerk sign-in/sign-up form with Google or Microsoft. Press Ctrl+C in the terminal to stop the server.

## Temporary public demo with Cloudflare Tunnel

This publishes the local prototype at `https://aws.harley.software` while both the app server and tunnel are running. It does not open an inbound firewall port; `cloudflared` makes an outbound connection and forwards traffic to the loopback-only server. Use this for a short presentation demo only, not for real student data or production use.

You need the `harley.software` zone active in your Cloudflare account. If it is not already managed there, confirm all existing DNS records before changing nameservers.

1. Install `cloudflared` using the [official Windows instructions](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/do-more-with-tunnels/local-management/create-local-tunnel/).
2. From the project folder, sign in, create a named tunnel, and create its DNS route:

   ```powershell
   cloudflared tunnel login
   cloudflared tunnel create aws-student-hub
   cloudflared tunnel route dns aws-student-hub aws.harley.software
   ```

3. Copy the example configuration and edit it with the tunnel UUID and the credentials-file path printed/created by `cloudflared tunnel create`:

   ```powershell
   Copy-Item .\cloudflared\config.example.yml .\cloudflared\config.yml
   notepad .\cloudflared\config.yml
   ```

   Keep the tunnel credentials JSON in `%USERPROFILE%\.cloudflared\`, outside the repository. The active `cloudflared\config.yml` is ignored by Git; do not copy credentials into the project.
4. In `.env`, set `PUBLIC_ORIGIN=https://aws.harley.software`. In the Clerk dashboard, allow `https://aws.harley.software` as a frontend origin and ensure the sign-in redirect settings include it. Keep the existing Suffolk email and Google/Microsoft restrictions. No additional Clerk key is needed.
5. Start the app in one PowerShell window using the command above. In a second window, run:

   ```powershell
   cloudflared tunnel --config .\cloudflared\config.yml run aws-student-hub
   ```

6. Open <https://aws.harley.software/>. When the demo is over, press Ctrl+C in both windows. The DNS record may remain, but the page will be unavailable while the tunnel is stopped.

The tunnel configuration routes only `aws.harley.software` to `127.0.0.1:8000`, with a 404 fallback for other hostnames. The server uses `PUBLIC_ORIGIN` when validating Clerk sessions, so it must match the HTTPS URL exactly. The prototype still contains sample timetable and assignment data, and the chat is not monitored; do not enter personal or sensitive information.

The server checks for a verified `@suffolk.ac.uk` or `@gapps.suffolk.ac.uk` address on the Clerk account, plus a linked Google/Microsoft provider. A verified school address is accepted even if it is not the account's primary email; when multiple school addresses are verified, the primary address is used when possible. If account verification fails, the page keeps the session and shows the reason with retry/sign-out options instead of silently returning to sign-in. The app uses the selected email's prefix as the username and displays the Clerk name when available. It verifies session token signatures using Clerk's JWKS, plus token expiry, issuer, and authorized party. Avoid entering personal or sensitive information. This local prototype is not monitored or a substitute for college support; do not expose it publicly without reviewing deployment origins, authentication, abuse protection, and privacy requirements.

If the page says the local server cannot be reached, start `server.ps1` with the command above and reload. The chat tries the configured OpenRouter model first, then two free fallback models. If every OpenRouter model fails, the tutor uses a randomly selected, clearly labelled mock reply. OpenRouter `429` responses can mean a provider is temporarily busy or that the account has reached its free-model request limit. Model fallbacks may help with provider-specific limits; they cannot bypass an account-wide quota. For account limits, check the OpenRouter key usage page and wait for its reset. Authentication, invalid requests, and local server connection errors are still reported normally. The server reports provider status codes without logging API keys or chat contents.