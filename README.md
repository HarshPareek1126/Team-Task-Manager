# 🚀 Team Task Manager

A full-stack task management app with Flutter frontend and Node.js/Express backend, deployed on Railway.

## 🛠 Tech Stack

| Layer    | Technology                        |
|----------|-----------------------------------|
| Frontend | Flutter (Web + Mobile)            |
| Backend  | Node.js + Express.js              |
| Database | PostgreSQL                        |
| Auth     | JWT (JSON Web Tokens)             |
| Deploy   | Railway (Backend + DB)            |

---

## ✅ Features

- **Authentication** — Signup / Login with JWT, persistent sessions
- **Role-Based Access** — Global Admin vs Member; per-project Admin vs Member
- **Project Management** — Create, update, delete projects; add/remove team members
- **Task Management** — Create tasks, assign to members, set due dates, update status
- **Status Tracking** — To Do / In Progress / Done with filtering
- **Dashboard** — Task summary stats, overdue tasks, recent activity
- **Overdue Detection** — Automatic overdue flagging based on due date

---

## 📁 Project Structure

```
team-task-manager/
├── backend/                    # Node.js + Express REST API
│   ├── src/
│   │   ├── db/
│   │   │   ├── pool.js         # PostgreSQL connection
│   │   │   └── schema.sql      # Database schema (auto-initialized)
│   │   ├── middleware/
│   │   │   └── auth.js         # JWT middleware
│   │   ├── routes/
│   │   │   ├── auth.js         # /api/auth/*
│   │   │   ├── projects.js     # /api/projects/*
│   │   │   ├── tasks.js        # /api/tasks/*
│   │   │   └── dashboard.js    # /api/dashboard
│   │   └── index.js            # App entry point
│   ├── .env.example
│   ├── package.json
│   └── railway.json
│
└── frontend/                   # Flutter app
    ├── lib/
    │   ├── config/
    │   │   ├── api_config.dart  # API URLs
    │   │   └── theme.dart       # App theme & colors
    │   ├── models/
    │   │   └── models.dart      # User, Project, Task models
    │   ├── providers/
    │   │   └── auth_provider.dart
    │   ├── screens/
    │   │   ├── auth_screen.dart     # Login + Signup
    │   │   ├── dashboard_screen.dart
    │   │   └── projects_screen.dart # Projects list + Project detail
    │   ├── services/
    │   │   └── api_service.dart    # All HTTP calls
    │   └── main.dart
    └── pubspec.yaml
```

---

## ⚙️ Local Setup

### 1. Backend

```bash
cd backend
npm install
cp .env.example .env
# Edit .env with your PostgreSQL connection string
npm run dev
```

> The schema auto-initializes on first run. No manual SQL needed!

### 2. Frontend

```bash
cd frontend
flutter pub get

# For web
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:5000

# For mobile (update API_BASE_URL to your machine's IP)
flutter run --dart-define=API_BASE_URL=http://192.168.x.x:5000
```

---

## 🌐 Deployment on Railway

### Step 1 — Deploy Backend

1. Create a new project on [Railway](https://railway.app)
2. Add a **PostgreSQL** service — Railway auto-provides `DATABASE_URL`
3. Add a **new service** → connect your GitHub repo → set Root Directory: `backend`
4. Set environment variables:
   ```
   JWT_SECRET=your_very_long_random_secret_here
   NODE_ENV=production
   ```
5. Railway auto-detects Node.js and uses `npm start`
6. Copy your backend's public URL (e.g. `https://yourapp.up.railway.app`)

### Step 2 — Deploy Flutter Web

```bash
cd frontend
flutter build web --dart-define=API_BASE_URL=https://yourapp.up.railway.app
```

Then deploy the `build/web` folder to:
- [Vercel](https://vercel.com) (drag & drop)
- [Netlify](https://netlify.com)  
- Or add as a static site on Railway

---

## 🔌 REST API Reference

### Auth
| Method | Endpoint          | Auth | Description        |
|--------|-------------------|------|--------------------|
| POST   | /api/auth/signup  | ❌   | Register user      |
| POST   | /api/auth/login   | ❌   | Login, get JWT     |
| GET    | /api/auth/me      | ✅   | Get current user   |

### Projects
| Method | Endpoint                              | Role         | Description         |
|--------|---------------------------------------|--------------|---------------------|
| GET    | /api/projects                         | Member       | List my projects    |
| POST   | /api/projects                         | Any          | Create project      |
| GET    | /api/projects/:id                     | Member       | Get project details |
| PUT    | /api/projects/:id                     | Project Admin| Update project      |
| DELETE | /api/projects/:id                     | Project Admin| Delete project      |
| POST   | /api/projects/:id/members             | Project Admin| Add member          |
| DELETE | /api/projects/:id/members/:userId     | Project Admin| Remove member       |

### Tasks
| Method | Endpoint        | Description                             |
|--------|-----------------|-----------------------------------------|
| GET    | /api/tasks      | List tasks (`?project_id=&status=`)     |
| POST   | /api/tasks      | Create task                             |
| GET    | /api/tasks/:id  | Get task detail                         |
| PUT    | /api/tasks/:id  | Update task (title/status/assignee)     |
| DELETE | /api/tasks/:id  | Delete (admin or creator)               |

### Dashboard
| Method | Endpoint        | Description                             |
|--------|-----------------|-----------------------------------------|
| GET    | /api/dashboard  | Summary stats, overdue, recent tasks    |

---

## 🔐 Role-Based Access Control

| Action                    | Global Admin | Project Admin | Member |
|---------------------------|:---:|:---:|:---:|
| Create project            | ✅  | ✅  | ✅  |
| Update/delete project     | ✅  | ✅  | ❌  |
| Add/remove members        | ✅  | ✅  | ❌  |
| Create task               | ✅  | ✅  | ✅  |
| Update any task           | ✅  | ✅  | own only |
| Delete task               | ✅  | ✅  | creator only |

---

## 📦 Environment Variables

```env
PORT=5000
DATABASE_URL=postgresql://user:pass@host:5432/dbname
JWT_SECRET=change_this_to_a_random_32_char_string
NODE_ENV=production
```
