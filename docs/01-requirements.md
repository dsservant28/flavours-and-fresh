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
| G-3 | Running cost close to ₹0 per month (domain and SMS OTP are the expected costs) |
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
| **Customer** | Orders from a phone. Logs in with name, mobile number and an SMS OTP. |
| **Store admin** | The owner or staff. Manages orders, products, stock and store settings. |
| **AI service** | An internal system actor that provides the AI features. |
| **Notification service** | An internal system actor that sends alerts to the store (Telegram). |

### 2.2 Catalog size and type
- Up to **500 products** in categories such as Fruits, Vegetables, Dairy, Packaged Food and Sweets.
- Items are sold **by weight** (250 g, 500 g, 1 kg) or **by piece or packet**.

### 2.3 Assumptions
- One store and one delivery area. The store delivers with its own staff.
- Customers use mid-range Android phones on 4G.
- The admin is usually on a phone or laptop inside the store.

---

## 3. Functional requirements

Priority uses MoSCoW: **M** = Must, **S** = Should, **C** = Could.

### 3.1 Customer: account and login
| ID | Requirement | Priority |
|---|---|---|
| FR-AUTH-01 | A customer signs up or logs in with **name and mobile number**, verified by a **one-time password sent by SMS** | M |
| FR-AUTH-02 | An OTP expires after a short time and has a limit on retries and resends | M |
| FR-AUTH-03 | A customer stays logged in on their device until they log out | M |
| FR-AUTH-04 | A customer can save several delivery addresses (with an optional landmark) and choose one at checkout | M |
| FR-AUTH-05 | A customer can edit their name and addresses | S |
| FR-AUTH-06 | A customer can delete their account and personal data | S |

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
| FR-CART-04 | A banner appears and checkout is blocked when the store is closed | M |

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

### 3.4 Store admin
| ID | Requirement | Priority |
|---|---|---|
| FR-ADM-01 | Admin login with email and password. Only approved admin accounts can log in. | M |
| FR-ADM-02 | A new order appears **in real time** with a sound, without refreshing the page | M |
| FR-ADM-03 | Change the order status and the ETA, or cancel the order. Cancelling returns the stock. | M |
| FR-ADM-04 | Mark COD as collected | M |
| FR-ADM-05 | Create and edit categories, products, options, prices, MRP, photos and stock. Hide an item without deleting it. | M |
| FR-ADM-06 | Store settings: open or closed, delivery charge, free-delivery threshold, minimum order and default ETA | M |
| FR-ADM-07 | Daily summary: order count, revenue and top items | S |
| FR-ADM-08 | Export orders as CSV | S |
| FR-ADM-09 | Print or share a packing slip for an order | C |

### 3.5 Notifications
| ID | Requirement | Priority |
|---|---|---|
| FR-NOT-01 | Every new order sends an alert to the store's **Telegram**, even when the admin app is closed | M |
| FR-NOT-02 | The customer's status page updates when the admin changes the status | S |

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
| FR-AI-01 | **Smart search** | Understands meaning, not just exact words, for example "something for fever", "palak paneer ingredients", "doodh" or misspellings. Returns relevant products from the catalog. | M |
| FR-AI-02 | **Shopping list to cart** | The customer types, pastes or **photographs** a handwritten list ("2 kg pyaz, 1 doodh, dhaniya"). The system matches each line to a product, option and quantity and shows a proposed cart that the customer reviews and confirms. Lines it can't match are clearly marked. | M |
| FR-AI-03a | **Admin: product descriptions** | Generate a short description for a product that the admin can edit before saving | S |
| FR-AI-03b | **Admin: category suggestion** | Suggest a category for a new product | C |
| FR-AI-03c | **Admin: bill to catalog** | The admin photographs a supplier bill. The system extracts the items, quantities and prices into a draft list that the admin reviews before importing. | S |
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
| NFR-06 | Cost | Total running cost ≈ ₹0 plus the domain and the SMS OTP charges |
| NFR-07 | Maintainability | Typed code (TypeScript and Python type hints), version-controlled database migrations and documented decisions |
| NFR-08 | Testability | Automated tests for database rules, the API and the main user flows, run in CI on every push |
| NFR-09 | Backup | The full database is exported at least weekly |
| NFR-10 | Abuse protection | Rate limits on OTP requests, order placement and AI calls |

---

## 6. Constraints and compliance

| ID | Constraint |
|---|---|
| C-01 | Online payment is excluded from v1. Payment is COD only. |
| C-02 | **SMS OTP in India** needs a paid SMS provider and **DLT registration** under TRAI rules (sender ID and message template). This is the main recurring cost. |
| C-03 | **FSSAI.** The store's FSSAI licence number must be shown in the app. The licence must cover online sales. |
| C-04 | **Privacy (DPDP Act 2023).** Collect only the data needed for delivery, show a privacy notice and support account deletion (FR-AUTH-06). |
| C-05 | Free-tier hosting limits: databases can pause when inactive, and free Python hosts can sleep. The design must handle both. |

---

## 7. Open questions (to resolve before or during Design)

1. Delivery area: which pincodes or what radius?
2. Store hours, and what happens to orders placed outside them?
3. Language: English only, or also Hindi or a regional language?
4. SMS provider choice and DLT registration: who registers, and under which business name?
5. Delivery charge rules: a flat charge, or one that depends on distance?
6. Domain name.
