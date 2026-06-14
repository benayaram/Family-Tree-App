# Product Requirements Document (PRD)

## Project Name: Family Tree & Memory Hub

---

## 1. Project Overview & Objectives
The **Family Tree & Memory Hub** is a private, secure, and cross-platform mobile application designed to help families preserve their lineage, document historical milestones, and communicate in real-time. It acts as a digital family vault where memories, documentation, and relationships are mapped chronologically and visually.

### Key Objectives
*   **Lineage Visualisation**: Provide multiple interactive views of family relations (visual canvas, generational list, birth timeline).
*   **Privacy & Restricted Access**: Enforce strict invite-only signup where new users must claim a predefined profile node using a security invite code.
*   **Memory Archival**: Allow members to upload memories (stories, milestones) and verify/zoom historical documents (PDFs, photos).
*   **Real-time Communication**: Enable direct 1-to-1 messaging and family-wide group chat, complete with dynamic unread message badging.

---

## 2. Target Audience & Personas
1.  **Family Admins**: Tech-savvy family members who initiate the family tree, create profiles, link relationships, generate invite codes, and manage user claims.
2.  **General Family Members**: Users who join an existing tree, upload stories/photos, view historical records, and chat with relatives.
3.  **Family Elders**: Older generations who browse the tree, view the registry directory, share historic anecdotes, and consume family updates.

---

## 3. Features List & Technical Specifications

### Feature Area 1: Registration & Access Control (Invite-Only)
*   **Create New Tree**: Anyone can register a new family tree, which automatically generates a unique Family Tree Code (e.g. `FAM-XXXXXX`) and marks the founder as the root node and Tree Admin.
*   **Restricted Join Flow (Unclaimed Node Claiming)**:
    *   New users entering an existing Family Code must select an unclaimed profile node from a dropdown of profiles created by the Tree Admin.
    *   A secure 6-digit invite code (set by the Admin) must be input and validated.
    *   Once successfully claimed, the profile node's `linkedUserId` is set, linking that user to their tree node permanently.

### Feature Area 2: Interactive Family Tree Views
1.  **Interactive Canvas View (Default)**:
    *   Interactive, pan-and-zoom surface using a double-tap to refocus.
    *    লাইন representation of relationships: Emerald Green curves for lineage (parent-child), Amber Gold lines for spouses, and Cyan lines for siblings.
2.  **Generational List View**:
    *   A structured, collapsible, and indented text-based tree starting from the oldest roots.
    *   Spouses are shown inline (e.g. `John Doe ⚭ Jane Smith`).
    *   Includes quick actions to refocus the main canvas or go directly to detail pages.
3.  **Birth Timeline View**:
    *   Chronological vertical list of all members sorted by birth year.
    *   Displays lifetime spans (e.g. `1940 - 2012`), age, and short biography excerpts.

### Feature Area 3: Profile Details & Preset Links
*   **Biographical Registry**: Detailed card showing name, gender, dates of birth/death, and personal biography.
*   **Invite Code Management**: Admins can set or update 6-digit security codes for unlinked profiles directly from their bio tab.
*   **Quick Add Presets**: Admin-only action chips to instantly add:
    *   *Father / Mother* (child-to-parent lineage)
    *   *Husband / Wife* (spouse linkage)
    *   *Brother / Sister* (sibling linkage)
    *   *Son / Daughter* (parent-to-child lineage)
    *   Pre-fills gender and relationship types and disables user modifications on the edit form to prevent connection mismatches.

### Feature Area 4: Memory Vault & Document Archival
*   **Memories Feed**: A chronological feed on each member's profile where family members can submit stories, milestones, and text-based memories.
*   **Snackbar Confirmations**: Triggered notifications:
    *   Memory Added: `"Memory added to the user {ProfileName}"`
    *   Document Uploaded: `"Document is uploaded for the user {ProfileName}"`
*   **Document Viewer**:
    *   Images are opened in an interactive viewer supporting multi-touch pinch-to-zoom and panning.
    *   Non-images (PDFs/Docs) open a preview page with an "Open Document" button that loads the link securely in the native system web browser.

### Feature Area 5: Real-time Messaging & Badges
*   **Channel Routing**: Direct 1-to-1 chats between users, and a family-wide Group Chat room.
*   **Message Types**: Restricted strictly to text messages (voice messaging completely removed).
*   **Unread Notification Badges**:
    *   Red count badges on the main tree view AppBar chat icon.
    *   Inner TabBar badges on "Group Chat" and "Direct Messages" headers.
    *   Unread indicators on contact list tiles in the DM selection tab.
    *   Syncs unread totals to the OS launcher home screen badge using standard notification configurations.

---

## 4. User Flows

```mermaid
graph TD
    A[Start App] --> B{Is Authenticated?}
    B -- Yes --> C[Tree View Screen]
    B -- No --> D[Registration / Login Screen]
    
    D --> E{Has Family Code?}
    E -- No --> F[Register New Tree: Auto-generates Code & Root Profile]
    E -- Yes --> G[Select Unlinked Profile Node from Dropdown]
    G --> H[Input Admin-defined Security Code]
    H --> I[Validate Invite Code & Complete Claim]
    
    C --> J[View Selector: Canvas / Hierarchy List / Timeline]
    C --> K[Tap Member Profile]
    K --> L[Tabs: Biography / Memories / Documents]
    
    L --> M[Admin: Quick Presets / Set Invite Code]
    L --> N[Upload Memory / Document]
    
    C --> O[AppBar Chat Icon]
    O --> P[Chat Screen: Group Chat Tab / Direct Messages Tab]
```

---

## 5. Security & Technical Architecture
*   **Frontend**: Flutter (iOS & Android), State Management: Provider, Network Client: Http with SharedPreferences.
*   **Backend**: Node.js, Express, MongoDB (Mongoose Schema).
*   **Real-time Streaming**: Server-Sent Events (SSE) for low-overhead real-time message broadcasting.
*   **Cloud Storage**: Cloudinary for storing high-resolution profile photos and historical archives.
