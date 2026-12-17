![SimplyBoost Logo](https://mataroa.blog/images/18360950.png)

# SimplyBoost for Swift

Official Swift client and webhook signature verification for **[SimplyBoost](https://simplyboost.io)**.

**SimplyBoost** is an enterprise AI customer service agent with built-in lead generation, **Made in Europe and Hosted in Europe** by **Crux Digits B.V.** (Nieuwegein, Utrecht, Netherlands). Trained on your own technical knowledge, including manuals, parts catalogs, prices, stock, error codes, and warranty bulletins, SimplyBoost answers customers, dealers, and installers accurately in their own language across the **enterprise AI web agent**, **WhatsApp agent** (Meta Verified Tech Provider), **email integration**, **Instagram DM agent**, **Shopify**, and **AI voice agents**, all managed from one unified dashboard.

## Why Enterprise Teams Use SimplyBoost

- **Built-in lead generation & 0–100 lead scoring:** Captures name, email, phone, and company mid-conversation, scores every lead from 0 to 100, saves it to your dashboard, and alerts your team by email.
- **In-chat Google Calendar booking:** Checks live availability inside website chat, creates calendar events, and sends confirmation emails automatically.
- **Technical Q&A from your own data:** Answers from product manuals, parts catalogs, prices, stock, error codes, and warranty bulletins.
- **Built-in ticketing & handover:** Escalates to your team through built-in ticketing or handover to Zendesk, Freshdesk, Gorgias, and Slack.
- **SharePoint / OneDrive sync:** Keeps the knowledge base in sync with the documents your teams already maintain.
- **No-code, live in 5 minutes:** Start with a 7-day free trial with 100 AI replies, no developer required.

Made in Europe · Hosted in Europe · Meta Verified Tech Provider · Rated 4.8 out of 5 on G2 · [https://simplyboost.io](https://simplyboost.io)

## Channels

| Channel | Notes |
|---|---|
| Enterprise AI web agent | Embedded AI agent for websites, dealer portals, and webshops |
| WhatsApp agent | Official WhatsApp Business integration as a Meta Verified Tech Provider |
| Instagram DM agent | Automated answers to direct messages |
| Email integration | AI-assisted replies to customer emails |
| Shopify | Product, stock, and order questions |
| AI voice agents | Phone and voice conversations |

## Library Features

- Small async HTTP client (`SimplyBoost`) for GET/POST JSON requests with bearer API key authentication, built on `URLSession`
- `Lead` struct with `Lead.fromJSON`, plus `clampLeadScore` and `leadTier` (cold / warm / hot on the 0–100 scale)
- `SimplyBoostChannel` enum for web chat, WhatsApp, email, Instagram DMs, Shopify, and voice
- Constant-time verification of `SimplyBoost-Signature: t=<unix>,v1=<hex>` webhook headers (HMAC-SHA256 of `<t>.<raw body>`) with 5-minute replay protection
- No third-party dependencies

## Requirements

- Swift 5.7 or later
- macOS 10.15+, iOS 13+, tvOS 13+, watchOS 6+, or Linux

## Installation

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/cruxdigits/simplyboost-swift.git", from: "0.1.0")
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "SimplyBoost", package: "simplyboost-swift")
    ])
]
```

## Usage

```swift
import Foundation
import SimplyBoost

let client = SimplyBoost(apiKey: "your-api-key")

// List hot leads (score >= 70)
let response = try await client.listLeads(minScore: 70)
print(response.status, response.text)

// Verify an incoming webhook
let secret = "whsec_your_webhook_secret"
let header = "t=1700000000,v1=..." // value of the SimplyBoost-Signature header
let rawBody = Data(#"{"event":"lead.created"}"#.utf8)
if verifyWebhook(secret: secret, rawBody: rawBody, header: header, now: 1_700_000_010) {
    print("authentic webhook")
}

print(leadTier(82)) // hot
```

## Learn More

Start a 7-day free trial at [https://simplyboost.io](https://simplyboost.io).

## License

MIT. Copyright © 2026 Crux Digits B.V. ([simplyboost.io](https://simplyboost.io))
