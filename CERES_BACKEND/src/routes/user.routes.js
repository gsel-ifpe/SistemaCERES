// src/routes/user.routes.js
import express from 'express';
import { listUsers, createUser, deleteUser, resetPassword, getMe, updateMe } from '../controllers/user.controller.js';
import authMiddleware, { requireAdmin } from '../middleware/authMiddleware.js';

const router = express.Router();

router.get('/me',           authMiddleware, getMe);
router.put('/me',           authMiddleware, updateMe);
router.get('/',             authMiddleware, requireAdmin, listUsers);
router.post('/',            authMiddleware, requireAdmin, createUser);
router.delete('/:id',       authMiddleware, requireAdmin, deleteUser);
router.put('/:id/reset-password', authMiddleware, requireAdmin, resetPassword);

export default router;