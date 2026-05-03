const express = require('express');
const pool = require('../db/pool');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

// GET /api/dashboard — summary for the logged in user
router.get('/', authenticate, async (req, res) => {
  const userId = req.user.id;
  try {
    // Total projects
    const projects = await pool.query(
      'SELECT COUNT(*) FROM project_members WHERE user_id = $1',
      [userId]
    );

    // Tasks assigned to user
    const myTasks = await pool.query(
      `SELECT
        COUNT(*) FILTER (WHERE status = 'todo') AS todo,
        COUNT(*) FILTER (WHERE status = 'in_progress') AS in_progress,
        COUNT(*) FILTER (WHERE status = 'done') AS done,
        COUNT(*) AS total
       FROM tasks WHERE assigned_to = $1`,
      [userId]
    );

    // Overdue tasks assigned to user
    const overdue = await pool.query(
      `SELECT t.*, p.name AS project_name, u.name AS assigned_to_name
       FROM tasks t
       JOIN projects p ON p.id = t.project_id
       LEFT JOIN users u ON u.id = t.assigned_to
       WHERE t.assigned_to = $1
         AND t.due_date < CURRENT_DATE
         AND t.status != 'done'
       ORDER BY t.due_date ASC`,
      [userId]
    );

    // Recent tasks (last 5)
    const recent = await pool.query(
      `SELECT t.*, p.name AS project_name, u.name AS assigned_to_name
       FROM tasks t
       JOIN projects p ON p.id = t.project_id
       LEFT JOIN users u ON u.id = t.assigned_to
       JOIN project_members pm ON pm.project_id = t.project_id AND pm.user_id = $1
       ORDER BY t.updated_at DESC LIMIT 5`,
      [userId]
    );

    // My projects list
    const myProjects = await pool.query(
      `SELECT p.id, p.name, p.description, pm.role,
        COUNT(DISTINCT t.id) AS task_count,
        COUNT(DISTINCT pm2.id) AS member_count
       FROM projects p
       JOIN project_members pm ON pm.project_id = p.id AND pm.user_id = $1
       LEFT JOIN tasks t ON t.project_id = p.id
       LEFT JOIN project_members pm2 ON pm2.project_id = p.id
       GROUP BY p.id, p.name, p.description, pm.role
       ORDER BY p.created_at DESC`,
      [userId]
    );

    res.json({
      summary: {
        total_projects: parseInt(projects.rows[0].count),
        tasks: myTasks.rows[0],
      },
      overdue_tasks: overdue.rows,
      recent_tasks: recent.rows,
      projects: myProjects.rows,
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to fetch dashboard data' });
  }
});

module.exports = router;
