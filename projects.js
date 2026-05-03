const express = require('express');
const pool = require('../db/pool');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

// Helper: check if user is project admin
async function isProjectAdmin(projectId, userId) {
  const res = await pool.query(
    `SELECT role FROM project_members WHERE project_id = $1 AND user_id = $2`,
    [projectId, userId]
  );
  return res.rows.length > 0 && res.rows[0].role === 'admin';
}

// Helper: check membership
async function isProjectMember(projectId, userId) {
  const res = await pool.query(
    `SELECT id FROM project_members WHERE project_id = $1 AND user_id = $2`,
    [projectId, userId]
  );
  return res.rows.length > 0;
}

// GET /api/projects — list projects the user belongs to
router.get('/', authenticate, async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT p.*, u.name AS owner_name, pm.role AS my_role,
        (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id) AS task_count,
        (SELECT COUNT(*) FROM project_members pm2 WHERE pm2.project_id = p.id) AS member_count
       FROM projects p
       JOIN project_members pm ON pm.project_id = p.id AND pm.user_id = $1
       JOIN users u ON u.id = p.owner_id
       ORDER BY p.created_at DESC`,
      [req.user.id]
    );
    res.json(result.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to fetch projects' });
  }
});

// POST /api/projects — create project (creator becomes admin member)
router.post('/', authenticate, async (req, res) => {
  const { name, description } = req.body;
  if (!name) return res.status(400).json({ error: 'Project name is required' });

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const projResult = await client.query(
      `INSERT INTO projects (name, description, owner_id) VALUES ($1, $2, $3) RETURNING *`,
      [name, description || null, req.user.id]
    );
    const project = projResult.rows[0];

    // Auto-add creator as admin member
    await client.query(
      `INSERT INTO project_members (project_id, user_id, role) VALUES ($1, $2, 'admin')`,
      [project.id, req.user.id]
    );

    await client.query('COMMIT');
    res.status(201).json({ ...project, my_role: 'admin', task_count: 0, member_count: 1 });
  } catch (err) {
    await client.query('ROLLBACK');
    console.error(err);
    res.status(500).json({ error: 'Failed to create project' });
  } finally {
    client.release();
  }
});

// GET /api/projects/:id
router.get('/:id', authenticate, async (req, res) => {
  const { id } = req.params;
  try {
    if (!(await isProjectMember(id, req.user.id)))
      return res.status(403).json({ error: 'Access denied' });

    const proj = await pool.query(
      `SELECT p.*, u.name AS owner_name, pm.role AS my_role
       FROM projects p
       JOIN project_members pm ON pm.project_id = p.id AND pm.user_id = $2
       JOIN users u ON u.id = p.owner_id
       WHERE p.id = $1`,
      [id, req.user.id]
    );
    if (proj.rows.length === 0) return res.status(404).json({ error: 'Project not found' });

    const members = await pool.query(
      `SELECT u.id, u.name, u.email, pm.role, pm.joined_at
       FROM project_members pm JOIN users u ON u.id = pm.user_id
       WHERE pm.project_id = $1`,
      [id]
    );

    res.json({ ...proj.rows[0], members: members.rows });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to fetch project' });
  }
});

// PUT /api/projects/:id — update (project admin only)
router.put('/:id', authenticate, async (req, res) => {
  const { id } = req.params;
  const { name, description } = req.body;

  try {
    if (!(await isProjectAdmin(id, req.user.id)))
      return res.status(403).json({ error: 'Only project admins can update this project' });

    const result = await pool.query(
      `UPDATE projects SET name = COALESCE($1, name), description = COALESCE($2, description)
       WHERE id = $3 RETURNING *`,
      [name || null, description || null, id]
    );
    res.json(result.rows[0]);
  } catch (err) {
    res.status(500).json({ error: 'Failed to update project' });
  }
});

// DELETE /api/projects/:id — project admin only
router.delete('/:id', authenticate, async (req, res) => {
  const { id } = req.params;
  try {
    if (!(await isProjectAdmin(id, req.user.id)))
      return res.status(403).json({ error: 'Only project admins can delete this project' });

    await pool.query('DELETE FROM projects WHERE id = $1', [id]);
    res.json({ message: 'Project deleted' });
  } catch (err) {
    res.status(500).json({ error: 'Failed to delete project' });
  }
});

// POST /api/projects/:id/members — add member (admin only)
router.post('/:id/members', authenticate, async (req, res) => {
  const { id } = req.params;
  const { email, role } = req.body;

  if (!email) return res.status(400).json({ error: 'Email is required' });

  try {
    if (!(await isProjectAdmin(id, req.user.id)))
      return res.status(403).json({ error: 'Only project admins can add members' });

    const userResult = await pool.query('SELECT id, name, email FROM users WHERE email = $1', [email]);
    if (userResult.rows.length === 0)
      return res.status(404).json({ error: 'User not found with that email' });

    const newUser = userResult.rows[0];
    const memberRole = role === 'admin' ? 'admin' : 'member';

    await pool.query(
      `INSERT INTO project_members (project_id, user_id, role)
       VALUES ($1, $2, $3)
       ON CONFLICT (project_id, user_id) DO UPDATE SET role = $3`,
      [id, newUser.id, memberRole]
    );

    res.json({ message: 'Member added', user: newUser, role: memberRole });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to add member' });
  }
});

// DELETE /api/projects/:id/members/:userId — remove member (admin only)
router.delete('/:id/members/:userId', authenticate, async (req, res) => {
  const { id, userId } = req.params;
  try {
    if (!(await isProjectAdmin(id, req.user.id)))
      return res.status(403).json({ error: 'Only project admins can remove members' });

    await pool.query(
      'DELETE FROM project_members WHERE project_id = $1 AND user_id = $2',
      [id, userId]
    );
    res.json({ message: 'Member removed' });
  } catch (err) {
    res.status(500).json({ error: 'Failed to remove member' });
  }
});

module.exports = router;
