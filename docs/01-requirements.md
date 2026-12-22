# 01 · Software Requirements Specification (SRS)

| | |
|---|---|
| Project | Flavours and Fresh: quick-commerce ordering app for a single grocery store |
| Phase | 1 of the SDLC: Requirements |
| Status | Draft v0.1, under review |
| Last updated | 2026-12-22 |

This document says **what** the system must do. It does not say **how**. Technology choices appear only where they are fixed constraints. Design decisions go in `02-design.md`.

---

## 1. Introduction

### 1.1 Purpose
Flavours and Fresh is a physical store that sells fruits, vegetables, dairy and packaged, licensed food items. Customers should be able to order from their phone and have the store deliver within a short time, in the style of quick-commerce apps. The store runs and delivers the orders itself.

### 1.2 Scope
**In scope (v1):** a customer app, a store (admin) app, real-time order alerts, cash on delivery, and four generative-AI features (section 4).

**Out of scope (v1):** online payment, live rider tracking, multiple stores, a delivery-partner app, coupons and loyalty, and a Play Store release.

### 1.3 Business goals
| ID | Goal |
|---|---|
| G-1 | Take orders online without paying commission to marketplaces (Swiggy, Dukaan and others) |
| G-2 | The store sees every order within seconds |
| G-3 | Running cost close to ₹0 per month (the domain is the only expected cost) |
| G-4 | Reliable enough for daily business use |

### 1.4 Definitions
- **Product:** an item such as "Tomato".
- **Option (variant):** a sellable size of a product with its own price, such as "500 g" or "1 kg".
- **Base unit:** grams for weight items, pieces for piece items. Stock is counted in base units.
- **COD:** cash on delivery.
- **ETA:** estimated delivery time, set by the store.
- **PWA:** progressive web app, a website that can be installed on a phone home screen.

---

## 2. Overall description

### 2.1 Users (actors)
| Actor | Description |
|---|---|
| **Customer** | Orders from a phone. Logs in with Google and gives a mobile number for delivery. |
| **Store admin** | The owner or staff. Manages orders, products, stock and store settings. |
| **AI service** | An internal system actor that provides the AI features. |
| **Notification service** | An internal system actor that sends web push notifications to the store. |

### 2.2 Catalog size and type
- Up to **500 products** in categories such as Fruits, Vegetables, Dairy, Packaged Food and Sweets.
- Items are sold **by weight** (250 g, 500 g, 1 kg) or **by piece or packet**.

### 2.3 Assumptions
- One store. The delivery area is **all of Hyderabad**. The store delivers with its own staff.
- Store hours are **7:00 AM to 9:00 PM IST**. All times in the system are Indian Standard Time.
- Customers use mid-range Android phones on 4G.
- The admin is usually on a phone or laptop inside the store.

---

## 3. Functional requirements

Priority uses MoSCoW: **M** = Must, **S** = Should, **C** = Could.

### 3.1 Customer: account and login
| ID | Requirement | Priority |
|---|---|---|
| FR-AUTH-01 | A customer signs up or logs in with **"Continue with Google"** only. There are no passwords, codes or email login in v1. | M |
| FR-AUTH-02 | On first login, the customer confirms their name (filled in from Google) and enters their mobile number (FR-AUTH-07) before ordering | M |
| FR-AUTH-03 | A customer stays logged in on their device until they log out | M |
| FR-AUTH-04 | A customer can save several delivery addresses (with an optional landmark) and choose one at checkout | M |
| FR-AUTH-05 | A customer can edit their name and addresses | S |
| FR-AUTH-06 | A customer can delete their account and personal data | S |
| FR-AUTH-07 | A **mobile number** is required on the customer profile or at checkout, for delivery calls. It is not verified by OTP in v1. | M |
| FR-AUTH-08 | The admin can see whether this is a customer's **first order**, so the store can call to confirm it before accepting | M |

### 3.2 Customer: browsing and cart
| ID | Requirement | Priority |
|---|---|---|
| FR-CAT-01 | Browse categories, then the products in each category | M |
| FR-CAT-02 | Each product shows its photo, name, options with prices, and the MRP struck through when there is a discount | M |
| FR-CAT-03 | Out-of-stock options are shown as unavailable and can't be added to the cart | M |
| FR-CAT-04 | Basic keyword search by product name | M |
| FR-CART-01 | Add, change the quantity of, and remove items in the cart | M |
| FR-CART-02 | The cart survives closing the app | M |
| FR-CART-03 | The cart shows the subtotal, the delivery charge, the free-delivery threshold and the minimum order value | M |
| FR-CART-04 | **Outside store hours**, a banner says "Orders placed now will be delivered tomorrow from 7 AM", and checkout is still allowed. When the admin **pauses** the store with a manual switch (holiday, emergency), a banner appears and checkout is blocked. | M |

### 3.3 Customer: ordering
| ID | Requirement | Priority |
|---|---|---|
| FR-ORD-01 | Place an order with a saved address and **COD** as the payment method | M |
| FR-ORD-02 | **The server calculates final prices and totals.** Prices sent by the client are never trusted. | M |
| FR-ORD-03 | Stock is checked and reserved when the order is placed. Two customers can't buy the same last unit. | M |
| FR-ORD-04 | The customer sees a confirmation with the order number, the total and the ETA | M |
| FR-ORD-05 | The order status page shows Placed → Accepted → Out for delivery → Delivered, or Cancelled | M |
| FR-ORD-06 | Order history with **reorder** in one tap | S |
| FR-ORD-07 | The customer can cancel the order while it is still "Placed" (not yet accepted) | S |
| FR-ORD-08 | The delivery address must be **in Hyderabad**. This is checked by pincode against a list the admin can edit. | M |
| FR-ORD-09 | Orders placed **outside store hours** are accepted and scheduled for **next-day delivery** from opening time. The customer is told before placing the order, and the confirmation shows the next-day ETA. | M |

### 3.4 Store admin
| ID | Requirement | Priority |
|---|---|---|
| FR-ADM-01 | Admin login with email and password. Only approved admin accounts can log in. | M |
| FR-ADM-02 | A new order appears **in real time** with a sound, without refreshing the page | M |
| FR-ADM-03 | Change the order status and the ETA, or cancel the order. Cancelling returns the stock. | M |
| FR-ADM-04 | Mark COD as collected | M |
| FR-ADM-05 | Create and edit categories, products, options, prices, MRP, photos and stock. Hide an item without deleting it. | M |
| FR-ADM-06 | Store settings: store hours, the manual pause switch, the delivery pincode list, delivery charge, free-delivery threshold, minimum order, default ETA and the reminder times | M |
| FR-ADM-07 | Daily summary: order count, revenue and top items | S |
| FR-ADM-08 | Export orders as CSV | S |
| FR-ADM-09 | Print or share a packing slip for an order | C |

### 3.5 Notifications
| ID | Requirement | Priority |
|---|---|---|
| FR-NOT-01 | Every new order, **including orders placed outside store hours**, sends a **web push notification** to the store's admin devices, even when the admin app is closed. It shows only the order number and amount, with **no customer personal data**. Tapping it opens the order in the admin app. | M |
| FR-NOT-02 | The customer's status page updates when the admin changes the status | S |
| FR-NOT-03 | If an order is still not accepted **15 minutes** after it was placed, send a reminder push notification, then **repeat it every 5 minutes** until the order is accepted or cancelled. Both times can be changed in store settings. For an order placed outside store hours, the 15 minutes start at opening time (7 AM), so there are no reminders overnight. | M |

### 3.6 Language
| ID | Requirement | Priority |
|---|---|---|
| FR-LANG-01 | The customer app is in **English** by default. Customers can switch to **Telugu** or **Hindi**, and the choice is remembered. | M |
| FR-LANG-02 | Categories and products can have Telugu and Hindi names. If a translation is missing, the English name is shown. | S |
| FR-LANG-03 | The admin app is in English only | M |

---

## 4. Generative AI requirements

**General rules for every AI feature:**
- **AI-R1 Graceful degradation.** If the AI service is slow or down, the shop still works, and only the AI feature is unavailable.
- **AI-R2 Human in the loop.** AI never places orders, changes prices or saves catalog data on its own. A person always confirms.
- **AI-R3 Grounded output.** AI may suggest only products that exist in the catalog. It never invents items or prices.
- **AI-R4 Cost control.** Rate limits per user, and free-tier models where possible.
- **AI-R5 Privacy.** No customer phone numbers or addresses are sent to the AI provider.

| ID | Feature | Requirement | Priority |
|---|---|---|---|
| FR-AI-01 | **Smart search** | Understands meaning, not just exact words, for example "something for fever", "palak paneer ingredients", Hindi or Telugu words such as "doodh" or "paalu" (in English or native script), or misspellings. Returns relevant products from the catalog. | M |
| FR-AI-02 | **Shopping list to cart** | The customer types, pastes or **photographs** a handwritten list ("2 kg pyaz, 1 doodh, dhaniya"). The system matches each line to a product, option and quantity and shows a proposed cart that the customer reviews and confirms. Lines it can't match are clearly marked. | M |
| FR-AI-03a | **Admin: product descriptions** | Generate a short description for a product that the admin can edit before saving | S |
| FR-AI-03b | **Admin: category suggestion** | Suggest a category for a new product | C |
| FR-AI-03c | **Admin: bill to catalog** | The admin photographs a supplier bill. The system extracts the items, quantities and prices into a draft list that the admin reviews before importing. | S |
| FR-AI-03d | **Admin: translations** | Suggest Telugu and Hindi names for products and categories. The admin reviews them before saving (supports FR-LANG-02). | S |
| FR-AI-04 | **Demand insights** | A weekly plain-language summary for the admin, such as "Tomatoes sold out before 6 pm on 3 days, consider stocking more". It is based on real order and stock data. | S |

---

## 5. Non-functional requirements

| ID | Category | Requirement |
|---|---|---|
| NFR-01 | Performance | The shop's first screen loads in under 3 s on 4G. A new order reaches the admin screen in under 5 s. |
| NFR-02 | Availability | Ordering must not depend on the AI service (see AI-R1). Target: no missed orders during store hours. |
| NFR-03 | Security | Database-level access control: customers see only their own orders, and only admins see all orders. No secret keys in frontend code. All traffic uses HTTPS. |
| NFR-04 | Data integrity | Money is stored as integer paise. Orders keep a snapshot of the price at the time of purchase. Stock never goes negative. |
| NFR-05 | Usability | Mobile-first, usable with one hand. Works on small screens (360 px wide). Installable as a PWA. |
| NFR-06 | Cost | Total running cost ≈ ₹0 plus the domain |
| NFR-07 | Maintainability | Typed code (TypeScript and Python type hints), version-controlled database migrations and documented decisions |
| NFR-08 | Testability | Automated tests for database rules, the API and the main user flows, run in CI on every push |
| NFR-09 | Backup | The full database is exported at least weekly |
| NFR-10 | Abuse protection | Rate limits on order placement and AI calls |

---

## 6. Constraints and compliance

| ID | Constraint |
|---|---|
| C-01 | Online payment is excluded from v1. Payment is COD only. |
| C-02 | **Google sign-in only in v1.** SMS OTP was rejected because it needs a paid provider and DLT registration under TRAI rules. Email OTP was dropped because it needs an email (SMTP) service and a verified domain, while almost all target users (Android) already have a Google account. Both can be added later as configuration in Supabase Auth, without a redesign. |
| C-03 | **FSSAI.** The store's FSSAI licence number must be shown in the app. The licence must cover online sales. |
| C-04 | **Privacy (DPDP Act 2023).** Collect only the data needed for delivery, show a privacy notice and support account deletion (FR-AUTH-06). |
| C-05 | Free-tier hosting limits: databases can pause when inactive, and free Python hosts can sleep. The design must handle both. |
| C-06 | **No third-party chat apps for store alerts** (Telegram, WhatsApp). This keeps customer data out of outside messaging services and costs nothing. Alerts use web push from our own admin PWA. |

---

## 7. Open questions (to resolve before or during Design)

1. ~~Delivery area~~: decided, all of Hyderabad, checked by pincode (FR-ORD-08)
2. ~~Store hours~~: decided, 7 AM to 9 PM, with next-day delivery for orders placed after hours (FR-ORD-09)
3. ~~Language~~: decided, English by default with Telugu and Hindi as options (section 3.6)
4. ~~Email provider~~: not needed in v1 (C-02). If email is added later, use Resend.
5. Delivery charge rules: a flat charge, or one that depends on distance? *Deferred. A flat charge is used until decided.*
6. ~~Domain name~~: decided, **fnfresh.in** as the main address, with **flavoursandfresh.in** redirecting to it. Both are `.in`. Availability still has to be checked at a registrar. The domain isn't needed for launch: v1 can go live on the free `.pages.dev` address.
