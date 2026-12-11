# JESUSTYSON IPL Auction 2027

Fan-made multiplayer IPL auction simulator. Frontend: GitHub Pages. Realtime backend: Supabase.

Unofficial and not affiliated with BCCI/IPL. The official IPL 2027 auction register lists 282 players.

## Setup

1. Enable GitHub Pages: **Settings → Pages → Deploy from a branch → main → /(root)**.
2. Create a Supabase project and run `supabase.sql` in its SQL Editor.
3. Enable **Anonymous Sign-ins** in Supabase Authentication.
4. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` at the top of `app.js`. Use only the anon/publishable key in browser code; never expose the service-role key.
5. Push to `main`. Expected Pages URL: https://obito-33.github.io/Iplmockauction/.

## Automatic official player pool

When the host verifies the Host PIN and creates a new auction room, the website automatically downloads the official six-page IPL 2027 auction PDF, verifies all 282 serial numbers (1–282), and inserts the players into that room in official order. The 39 auction sets, player names, country, role, Capped/Uncapped/Associate classification and exact reserve price are retained. The host does not need to select or upload a PDF/CSV manually.

The official source is the [IPL 2027 auction list PDF](https://www.iplt20.com/cms/files/jot2qw8s50z1/1C2rzkzPKzoAooxX6DUxJ2/98f575a1549feb25c4834476e1cfd4cb/TATA_IPL_2027_Auction_List_3rd_December.pdf). Automatic download requires the official host to be reachable from the browser with cross-origin access enabled.


## Features

- Create rooms and join with invite codes
- Ten franchise selections and starting purses
- Host adds players manually or imports the official PDF/CSV
- Live bids, purse accounting and SOLD/UNSOLD flow
- Supabase Realtime and server-side validation
- Members can only read auction rooms they have joined; joining uses the invite-code RPC

The bid increment is currently a simulator setting of ₹0.25 Cr, not a claim that this exactly reproduces the official auction bidding rules.

## Still requires owner setup and live verification

- Supabase project URL and anon/publishable key
- Run the SQL in Supabase and enable anonymous sign-in
- Enable GitHub Pages in repository Settings
- Test a host and at least one second participant on separate browsers/devices


## Participant session and auctioneer voice flow

- Participant sessions are restored on refresh using the browser's existing Supabase anonymous-auth session and the saved room code. The participant returns directly to the auction screen; the create/join entry buttons are hidden for that participant session.
- Host screen layout is unchanged.
- Browser speech synthesis announces the selected player and reserve price, every leading bid, SOLD/UNSOLD results, and when bidding opens. English (India) voices are preferred when the browser provides them; voice playback requires a browser gesture to unlock audio.
- After SOLD/UNSOLD, the next player is selected automatically after 2.5 seconds as a preview. The host presses START AUCTION to open the next bidding lot.

### Required Supabase migration

After pulling this update, run `auction-flow-voice-migration.sql` in the Supabase SQL Editor. This replaces the lot-advance function so it selects a preview without starting the timer, and adds the host-only `start_auction_lot` RPC used to begin bidding. Without this migration, the new Start Auction flow will return an RPC error.
