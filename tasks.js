const express = require('express');
const pool = require('../db/pool');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

async function isProjectMember(projectId, userId) {
  const res = await pool.query(
    'SELECT id FROM project_members WHERE project_id = $1 AND user_id = $2',
    [projectId, userId]
  );
  return res.rows.length > 0;
}

async function isProjectAdmin(projectId, userId) {
  const res = await pool.query(
    'SELECT role FROM project_members WHERE project_id = $1 AND user_id = $2',
    [projectId, userId]
  );
  return res.rows.length > 0 && res.rows[0].role === 'admin';
}

// GET /api/tasks?project_id=xxx  — tasks for a project
router.get('/', authenticate, async (req, res) => {
  const { project_id, status, assigned_to } = req.query;
  if (!project_id) return res.status(400).json({ error: 'project_id query param is required' });

  try {
    if (!(await isProjectMember(project_id, req.user.id)))
      return res.status(403).json({ error: 'Access denied' });

    let query = `
      SELECT t.*, u.name AS assigned_to_name, c.name AS created_by_name
      FROM tasks t
      LEFT JOIN users u ON u.id = t.assigned_to
      LEFT JOIN users c ON c.id = t.created_by
      WHERE t.project_id = $1
    `;
    const params = [project_id];

    if (status) {
      params.push(status);
      query += ` AND t.status = $${params.length}`;
    }
    if (assigned_to) {
      params.push(assigned_to);
      query += ` AND t.assigned_to = $${params.length}`;
    }

    query += ' ORDER BY t.created_at DESC';
    const result = await pool.query(query, params);
    res.json(result.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to fetch tasks' });
  }
});

// POST /api/tasks — create task (project member can create)
router.post('/', authenticate, async (req, res) => {
  const { title, description, project_id, assigned_to, due_date, status } = req.body;

  if (!title) return res.status(400).json({ error: 'Task title is required' });
  if (!project_id) return res.status(400).json({ error: 'project_id is required' });

  const validStatuses = ['todo', 'in_progress', 'done'];
  if (status && !validStatuses.includes(status))
    return res.status(400).json({ error: 'Invalid status. Use: todo, in_progress, done' });

  try {
    if (!(await isProjectMember(project_id, req.user.id)))
      return res.status(403).json({ error: 'You must be a project member to create tasks' });

    const result = await pool.query(
      `INSERT INTO tasks (title, description, project_id, assigned_to, created_by, status, due_date)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING *`,
      [
        title,
        description || null,
        project_id,
        assigned_to || null,
        req.user.id,
        status || 'todo',
        due_date || null,
      ]
    );

    // Fetch with user names
    const task = await pool.query(
      `SELECT t.*, u.name AS assigned_to_name, c.name AS created_by_name
       FROM tasks t
       LEFT JOIN users u ON u.id = t.assigned_to
       LEFT JOIN users c ON c.id = t.created_by
       WHERE t.id = $1`,
      [result.rows[0].id]
    );

    res.status(201).json(task.rows[0]);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to create task' });
  }
});

// GET /api/tasks/:id
router.get('/:id', authenticate, async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT t.*, u.name AS assigned_to_name, c.name AS created_by_name
       FROM tasks t
       LEFT JOIN users u ON u.id = t.assigned_to
       LEFT JOIN users c ON c.id = t.created_by
       WHERE t.id = $1`,
      [req.params.id]
    );
    if (result.rows.length === 0) return res.status(404).json({ error: 'Task not found' });

    const task = result.rows[0];
    if (!(await isProjectMember(task.project_id, req.user.id)))
      return res.status(403).json({ error: 'Access denied' });

    res.json(task);
  } catch (err) {
    res.status(500).json({ error: 'Failed to fetch task' });
  }
});

// PUT /api/tasks/:id — update task
router.put('/:id', authenticate, async (req, res) => {
  const { title, description, assigned_to, status, due_date } = req.body;
  const validStatuses = ['todo', 'in_progress', 'done'];

  if (status && !validStatuses.includes(status))
    return res.status(400).json({ error: 'Invalid status' });

  try {
    const existing = await pool.query('SELECT * FROM tasks WHERE id = $1', [req.params.id]);
    if (existing.rows.length === 0) return res.status(404).json({ error: 'Task not found' });

    const task = existing.rows[0];
    const isAdmin = await isProjectAdmin(task.project_id, req.user.id);
    const isCreator = task.created_by === req.user.id;
    const isAssignee = task.assigned_to === req.user.id;

    // Members can update status of their own tasks; admins can update everything
    if (!isAdmin && !isCreator && !isAssignee)
      return res.status(403).json({ error: 'You cannot edit this task' });

    const result = await pool.query(
      `UPDATE tasks SET
        title = COALESCE($1, title),
        description = COALESCE($2, description),
        assigned_to = COALESCE($3, assigned_to),
        status = COALESCE($4, status),
        due_date = COALESCE($5, due_date),
        updated_at = NOW()
       WHERE id = $6 RETURNING *`,
      [title || null, description || null, assigned_to || null, status || null, due_date || null, req.params.id]
    );

    const updated = await pool.query(
      `SELECT t.*, u.name AS assigned_to_name, c.name AS created_by_name
       FROM tasks t
       LEFT JOIN users u ON u.id = t.assigned_to
       LEFT JOIN users c ON c.id = t.created_by
       WHERE t.id = $1`,
      [result.rows[0].id]
    );

    res.json(updated.rows[0]);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to update task' });
  }
});

// DELETE /api/tasks/:id — admin or creator can delete
router.delete('/:id', authenticate, async (req, res) => {
  try {
    const existing = await pool.query('SELECT * FROM tasks WHERE id = $1', [req.params.id]);
    if (existing.rows.length === 0) return res.status(404).json({ error: 'Task not found' });

    const task = existing.rows[0];
    const isAdmin = await isProjectAdmin(task.project_id, req.user.id);
    const isCreator = task.created_by === req.user.id;

    if (!isAdmin && !isCreator)
      return res.status(403).json({ error: 'Only admins or task creators can delete tasks' });

    await pool.query('DELETE FROM tasks WHERE id = $1', [req.params.id]);
    res.json({ message: 'Task deleted' });
  } catch (err) {
    res.status(500).json({ error: 'Failed to delete task' });
  }
});

module.exports = router;
