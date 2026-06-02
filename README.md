# Lamynee Booking - iOS Merchant Application

This repository contains the native iOS application for **Lamynee Booking**, built specifically for salon owners (merchants) and managers.

## 🚀 Overview

The iOS application allows salon owners to:
*   Manage their daily agenda and schedules using a native interactive calendar grid.
*   Interact with customers over WhatsApp in real-time, switching seamlessly between AI automation and manual chat modes.
*   Receive instant push notifications for cancellations, new bookings, and requests for human intervention.
*   Manage staff rosters, shift configurations, and services catalogs.

## 🛠️ Technology Stack

*   **Platform:** iOS 17.0+
*   **UI Framework:** SwiftUI (MVVM architecture)
*   **Backend Integration:** Supabase (using [Supabase Swift SDK](https://github.com/supabase-community/supabase-swift))
*   **Authentication:** Native Apple Sign-In and Google Sign-In
*   **Real-time sync:** Supabase WebSockets (Realtime Postgres subscription)
*   **Localization:** Localized for English (`en`), German (`de`), and Vietnamese (`vi`).

## 📂 Code Structure

```text
LamyneeBooking/
├── LamyneeBookingApp.swift      # Application Entry point & SDK configuration
├── Models/                      # Decodable models mapping DB schema
├── Views/                       # SwiftUI Views (Auth, Calendar, Inbox, Settings)
├── ViewModels/                  # Business logic & Realtime subscriptions
└── Services/                    # Core managers (Supabase connection, Push alerts)
```

## ⚙️ Setup & Building

1.  Clone this repository.
2.  Open the workspace or project directory in Xcode 15+.
3.  Add your environment secrets in a local `Secrets.xcconfig` file:
    ```ini
    SUPABASE_URL = https://your-project-id.supabase.co
    SUPABASE_ANON_KEY = your-anonymous-key
    ```
4.  Configure signing identities for Apple and Google OAuth components.
5.  Build and run the project targeting iOS Simulator or a physical device.
