# UI/UX Design Guidelines: Family Tree & Memory Hub

This document defines the branding, aesthetics, typography, color system, and screen layout specifications for the **Family Tree & Memory Hub** project, matching the modern, light-blue premium layout concept.

---

## 1. Logo & App Icon Brand Representation
The brand includes a light logo and a premium dark squircle app icon.

### Brand Logo Concept
![Family Tree Brand Logo](C:\Users\USER\.gemini\antigravity-ide\brain\a8d02a31-d9e4-4a9a-9809-f7ed37d631e2\family_tree_logo_1781430210710.png)

### App Icon Concept
![Family Tree App Icon](file:///d:/Rekha/app_icon.png)

### Design Concept
*   **Symbolism**: Stylized line-art figures representing generations growing from a single trunk, representing unity, legacy, and lineage.
*   **Colors**: A gradient transitions from Sky Blue (freshness and trust) to Emerald Green (growth and health) and Amber Gold (warmth and heritage).
*   **Usage**: The brand logo is placed centered on light backgrounds, and the app icon represents the launcher tile and splash emblem on dark modes.

---

## 2. Color Palette System

The interface uses a premium, low-contrast dark mode foundation with luminous, functional accent colors to denote relationships and states.

| Theme Token | Color Value | Usage |
| :--- | :--- | :--- |
| **Primary Background** | `#0A0E1A` | Deep space dark cosmic base |
| **Card & Surface Background** | `#151F32` | Glassmorphism navy slate cards |
| **Border / Divider** | `#2A364F` | Cool grey-blue borders |
| **Lineage Accent (Emerald)** | `#10B981` | Focus states, lineage lines, and primary buttons |
| **Spouse Accent (Gold)** | `#F59E0B` | Spouse connection lines, warning alerts, gold accents |
| **Sibling Accent (Cyan)** | `#06B6D4` | Sibling relationship lines, sub-tabs |
| **Male Gender Token** | `#0EA5E9` | Highlights male profiles (Sky Blue) |
| **Female Gender Token** | `#EC4899` | Highlights female profiles (Vibrant Pink) |

---

## 3. Typography
*   **Font Family**: `Outfit` (Primary) & `Inter` (Secondary/Body).
*   **Weights**:
    *   **Headers & Titles**: `FontWeight.bold` (700) or `FontWeight.w600`.
    *   **Subheadings**: `FontWeight.w500`.
    *   **Body Texts**: `FontWeight.normal` (400) or `FontWeight.light` (300).
*   **Hierarchy**:
    *   App Bar Titles: `20sp`
    *   Section Headers: `12sp` (Uppercase with `letterSpacing: 1.5`)
    *   Card Labels: `14sp`
    *   Timestamps / Captions: `10sp` or `11sp`

---

## 4. UI/UX Layout Specifications

### A. Login & Splash Screen
*   Clean white-to-indigo gradient backdrop with faint circular vector ambient glows.
*   Centered App Logo and bold title `Family Tree & Memory Hub`.
*   Semi-transparent slate login form with rounded corners (`borderRadius: 20`) and active green focus borders.

### B. Tree Canvas Screen
*   **Segmented Controller**: Located at the top of the body, allowing users to toggle between **Interactive Canvas**, **Generational List**, and **Lifespan Timeline**.
*   **Canvas Card Elements**:
    *   Dimension: `170px` width x `145px` height.
    *   Border Radius: `16px` with subtle shadow glows.
    *   Male profiles render `#0EA5E9` outline; Female profiles render `#EC4899` outline.
    *   Center focus nodes are outlined in `#10B981` with a dark emerald background (`#0B3F2E`).
*   **Line Connectors**: Smooth cubic bezier curve pathways representing lineage lines dynamically drawn across coordinates.

### C. Profile & Bio Screen (Nested Scroll View)
*   **Flexible Space Header**: Displays high-resolution circular profile photo over a blue/purple gradient mesh background.
*   **Tab System**:
    1.  *Bio & Family*: Text-based biography, quick-add relative preset chips, and admin invite-code fields.
    2.  *Memories*: Interactive timeline lists where notes are presented inside cards.
    3.  *Documents*: Grid view (2 columns) displaying circular avatar/file previews of uploaded history files.

### D. Chat & DM Screen
*   **Header Bar**: Displays the family code with a tap-to-copy utility.
*   **Message Bubbles**:
    *   Self: Clean emerald green cards aligned right.
    *   Others: Sleek dark slate cards (`#151F32`) aligned left.
    *   All cards have rounded edges with a sharp corner pointing to the sender.
