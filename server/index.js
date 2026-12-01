// Expense API: stores the Flutter app's expenses in MongoDB
import express from 'express';
import cors from 'cors';
import { MongoClient } from 'mongodb';

const PORT = process.env.PORT || 3000;
const MONGO_URL = process.env.MONGO_URL || 'mongodb://localhost:27017';
const DB_NAME = process.env.DB_NAME || 'expense_app';

const CATEGORIES = ['food', 'travel', 'leisure', 'work'];

const client = new MongoClient(MONGO_URL);
await client.connect();
const expenses = client.db(DB_NAME).collection('expenses');
// The app makes its own ids, so look expenses up by that field
await expenses.createIndex({ id: 1 }, { unique: true });
console.log(`Connected to MongoDB database "${DB_NAME}"`);

// Checks a request body and returns a clean expense, or an error message
function parseExpense(id, body) {
  const { title, amount, date, category } = body ?? {};
  if (typeof title !== 'string' || title.trim() === '') return { error: 'title is required' };
  if (typeof amount !== 'number' || !(amount > 0)) return { error: 'amount must be a positive number' };
  if (typeof date !== 'string' || Number.isNaN(Date.parse(date))) return { error: 'date must be an ISO date string' };
  if (!CATEGORIES.includes(category)) return { error: `category must be one of ${CATEGORIES.join(', ')}` };
  return { expense: { id, title: title.trim(), amount, date, category } };
}

const app = express();
app.use(cors());
app.use(express.json());

app.get('/health', (req, res) => res.json({ ok: true }));

// List all expenses, newest first
app.get('/expenses', async (req, res) => {
  const list = await expenses
    .find({}, { projection: { _id: 0 } })
    .sort({ date: -1 })
    .toArray();
  res.json(list);
});

// Create or replace an expense. PUT keeps "Undo delete" safe to repeat.
app.put('/expenses/:id', async (req, res) => {
  const { expense, error } = parseExpense(req.params.id, req.body);
  if (error) return res.status(400).json({ error });
  await expenses.replaceOne({ id: expense.id }, expense, { upsert: true });
  res.json(expense);
});

app.delete('/expenses/:id', async (req, res) => {
  const result = await expenses.deleteOne({ id: req.params.id });
  if (result.deletedCount === 0) return res.status(404).json({ error: 'expense not found' });
  res.status(204).end();
});

// Express 5 forwards errors from async handlers here
app.use((err, req, res, next) => {
  console.error(err);
  res.status(500).json({ error: 'internal server error' });
});

const server = app.listen(PORT, () => {
  console.log(`Expense API listening on http://localhost:${PORT}`);
});

// Close the database connection cleanly on Ctrl+C or `docker stop`
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, async () => {
    server.close();
    await client.close();
    process.exit(0);
  });
}
