# expense_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Backend (Express + MongoDB)

The app stores expenses through the Express API in `server/`, which saves them in MongoDB.

**Everything in Docker:** copy `.env.example` to `.env`, set the passwords, then run
`docker compose up -d --build`.

| Service       | URL                    |
| ------------- | ---------------------- |
| Web app       | http://localhost:8088  |
| API           | http://localhost:3000  |
| Mongo Express | http://localhost:8081  |
| MongoDB       | mongodb://localhost:27018 (the Homebrew `mongod` keeps 27017) |

**Server without Docker** (needs a local `mongod`):

```sh
cd server
cp .env.example .env
npm install
npm run dev
```

The app calls `http://localhost:3000` (`http://10.0.2.2:3000` on the Android emulator).
On a real phone, pass your computer's address:
`flutter run --dart-define=API_URL=http://192.168.x.x:3000`

API: `GET /expenses`, `PUT /expenses/:id` (create or replace), `DELETE /expenses/:id`.
