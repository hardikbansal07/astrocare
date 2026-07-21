'use client';

import React, { useEffect, useState } from 'react';
import Link from 'next/link';
import { api } from '@/lib/api';
import { AdminUser } from '@/lib/types';
import {
  Search,
  CheckCircle2,
  Ban,
  Shield,
  Download,
  Trash2,
  Eye,
  X,
  UserCheck,
  ChevronLeft,
  ChevronRight,
} from 'lucide-react';
import toast from 'react-hot-toast';

export default function UsersPage() {
  const [users, setUsers] = useState<AdminUser[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);

  // Filters
  const [search, setSearch] = useState('');
  const [gender, setGender] = useState('');
  const [statusFilter, setStatusFilter] = useState('');
  const [roleFilter, setRoleFilter] = useState('');

  // Ban Modal state
  const [selectedUserForBan, setSelectedUserForBan] = useState<AdminUser | null>(null);
  const [banReason, setBanReason] = useState('Violation of community guidelines');
  const [banDuration, setBanDuration] = useState('7');

  const fetchUsers = async () => {
    setLoading(true);
    try {
      const res = await api.get('/admin/users', {
        params: {
          page,
          limit: 15,
          search,
          gender,
          status: statusFilter,
          role: roleFilter,
        },
      });
      setUsers(res.data.users);
      setTotal(res.data.total);
    } catch (err) {
      console.error('Failed to fetch users', err);
      toast.error('Failed to load users');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchUsers();
  }, [page, gender, statusFilter, roleFilter]);

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    fetchUsers();
  };

  const handleVerifyToggle = async (user: AdminUser) => {
    try {
      await api.patch(`/admin/users/${user.id}/verify`, {
        is_verified: !user.is_verified,
      });
      toast.success(user.is_verified ? 'Verification revoked' : 'User verified!');
      fetchUsers();
    } catch (err) {
      toast.error('Action failed');
    }
  };

  const handleBanSubmit = async () => {
    if (!selectedUserForBan) return;
    try {
      await api.patch(`/admin/users/${selectedUserForBan.id}/ban`, {
        banned: true,
        reason: banReason,
        duration_days: parseInt(banDuration),
      });
      toast.success(`User ${selectedUserForBan.username} banned`);
      setSelectedUserForBan(null);
      fetchUsers();
    } catch (err) {
      toast.error('Failed to ban user');
    }
  };

  const handleUnban = async (user: AdminUser) => {
    try {
      await api.patch(`/admin/users/${user.id}/ban`, {
        banned: false,
      });
      toast.success(`User ${user.username} unbanned`);
      fetchUsers();
    } catch (err) {
      toast.error('Failed to unban user');
    }
  };

  const handleRoleChange = async (user: AdminUser, newRole: string) => {
    try {
      await api.patch(`/admin/users/${user.id}/role`, { role: newRole });
      toast.success(`Role updated to ${newRole}`);
      fetchUsers();
    } catch (err: any) {
      toast.error(err.response?.data?.detail || 'Failed to update role');
    }
  };

  const handleDeleteUser = async (user: AdminUser) => {
    if (!confirm(`Are you sure you want to PERMANENTLY delete ${user.username}? This cannot be undone.`)) return;
    try {
      await api.delete(`/admin/users/${user.id}`);
      toast.success('User deleted');
      fetchUsers();
    } catch (err: any) {
      toast.error(err.response?.data?.detail || 'Failed to delete user');
    }
  };

  const handleExportCSV = async () => {
    try {
      const response = await api.get('/admin/users/export', { responseType: 'blob' });
      const url = window.URL.createObjectURL(new Blob([response.data]));
      const link = document.createElement('a');
      link.href = url;
      link.setAttribute('download', 'astrocare_users_export.csv');
      document.body.appendChild(link);
      link.click();
      toast.success('CSV Export downloaded!');
    } catch (err) {
      toast.error('Export failed');
    }
  };

  const totalPages = Math.ceil(total / 15);

  return (
    <div className="space-y-6">
      {/* Search and Action Bar */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-4 flex flex-wrap items-center justify-between gap-4 shadow-lg">
        <form onSubmit={handleSearchSubmit} className="flex items-center gap-2 flex-1 min-w-[280px]">
          <div className="relative flex-1">
            <Search className="w-4 h-4 text-slate-500 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search by username or display name..."
              className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm pl-10 pr-4 py-2.5 rounded-xl focus:outline-none focus:border-purple-500/50"
            />
          </div>
          <button
            type="submit"
            className="px-4 py-2.5 bg-purple-600 hover:bg-purple-500 text-white text-sm font-semibold rounded-xl transition-colors"
          >
            Search
          </button>
        </form>

        <div className="flex items-center gap-3 flex-wrap">
          {/* Gender Filter */}
          <select
            value={gender}
            onChange={(e) => { setGender(e.target.value); setPage(1); }}
            className="bg-[#0A0A0F] border border-[#1E1E3A] text-slate-300 text-xs px-3 py-2.5 rounded-xl focus:outline-none"
          >
            <option value="">All Genders</option>
            <option value="Male">Male</option>
            <option value="Female">Female</option>
            <option value="Other">Other</option>
          </select>

          {/* Status Filter */}
          <select
            value={statusFilter}
            onChange={(e) => { setStatusFilter(e.target.value); setPage(1); }}
            className="bg-[#0A0A0F] border border-[#1E1E3A] text-slate-300 text-xs px-3 py-2.5 rounded-xl focus:outline-none"
          >
            <option value="">All Statuses</option>
            <option value="active">Active</option>
            <option value="verified">Verified</option>
            <option value="banned">Banned</option>
          </select>

          {/* Export CSV Button */}
          <button
            onClick={handleExportCSV}
            className="px-4 py-2.5 bg-[#14142A] hover:bg-[#1E1E3A] text-slate-200 text-xs font-semibold rounded-xl border border-[#1E1E3A] transition-colors flex items-center gap-2"
          >
            <Download className="w-4 h-4 text-purple-400" />
            Export CSV
          </button>
        </div>
      </div>

      {/* Users Table */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl shadow-xl overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-[#1E1E3A] bg-[#0A0A0F]/60 text-xs uppercase tracking-wider text-slate-400">
                <th className="py-4 px-6">User</th>
                <th className="py-4 px-4">Gender</th>
                <th className="py-4 px-4">Nakshatra / Pada</th>
                <th className="py-4 px-4">Role</th>
                <th className="py-4 px-4">Status</th>
                <th className="py-4 px-4">Joined</th>
                <th className="py-4 px-6 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#1E1E3A] text-sm text-slate-300">
              {loading ? (
                <tr>
                  <td colSpan={7} className="text-center py-12 text-slate-500">
                    Loading users list...
                  </td>
                </tr>
              ) : users.length === 0 ? (
                <tr>
                  <td colSpan={7} className="text-center py-12 text-slate-500">
                    No users found matching criteria.
                  </td>
                </tr>
              ) : (
                users.map((u) => (
                  <tr key={u.id} className="hover:bg-[#14142A]/50 transition-colors">
                    <td className="py-4 px-6">
                      <div className="flex items-center gap-3">
                        <div className="w-10 h-10 rounded-full bg-purple-500/20 border border-purple-500/30 flex items-center justify-center font-bold text-purple-300 text-sm overflow-hidden flex-shrink-0">
                          {u.avatar_url ? (
                            <img src={u.avatar_url} alt="" className="w-full h-full object-cover" />
                          ) : (
                            u.username[0]?.toUpperCase()
                          )}
                        </div>
                        <div>
                          <div className="font-semibold text-slate-100 flex items-center gap-1.5">
                            {u.display_name || u.username}
                            {u.is_verified && (
                              <CheckCircle2 className="w-4 h-4 text-blue-400 fill-blue-400/20" />
                            )}
                          </div>
                          <div className="text-xs text-slate-400">@{u.username}</div>
                        </div>
                      </div>
                    </td>

                    <td className="py-4 px-4 text-xs font-medium text-slate-400">
                      {u.gender || '—'}
                    </td>

                    <td className="py-4 px-4 text-xs">
                      {u.nakshatra ? (
                        <span className="px-2 py-1 rounded-md bg-purple-500/10 text-purple-300 border border-purple-500/20">
                          N#{u.nakshatra} (Pada {u.pada || 1})
                        </span>
                      ) : (
                        <span className="text-slate-500">Not set</span>
                      )}
                    </td>

                    <td className="py-4 px-4">
                      <select
                        value={u.role}
                        onChange={(e) => handleRoleChange(u, e.target.value)}
                        className="bg-[#0A0A0F] border border-[#1E1E3A] text-slate-300 text-xs px-2 py-1 rounded-lg focus:outline-none"
                      >
                        <option value="user">User</option>
                        <option value="moderator">Moderator</option>
                        <option value="admin">Admin</option>
                        <option value="superadmin">Superadmin</option>
                      </select>
                    </td>

                    <td className="py-4 px-4">
                      {u.is_banned ? (
                        <span className="px-2.5 py-1 rounded-full text-xs font-semibold bg-red-500/10 text-red-400 border border-red-500/20 flex items-center gap-1 w-fit">
                          <Ban className="w-3 h-3" /> Banned
                        </span>
                      ) : (
                        <span className="px-2.5 py-1 rounded-full text-xs font-semibold bg-emerald-500/10 text-emerald-400 border border-emerald-500/20 flex items-center gap-1 w-fit">
                          Active
                        </span>
                      )}
                    </td>

                    <td className="py-4 px-4 text-xs text-slate-400">
                      {u.created_at ? new Date(u.created_at).toLocaleDateString() : '—'}
                    </td>

                    <td className="py-4 px-6 text-right">
                      <div className="flex items-center justify-end gap-2">
                        {/* View Detail */}
                        <Link
                          href={`/users/${u.id}`}
                          className="p-2 text-slate-400 hover:text-purple-400 hover:bg-purple-500/10 rounded-lg transition-colors"
                          title="View Profile"
                        >
                          <Eye className="w-4 h-4" />
                        </Link>

                        {/* Toggle Verify */}
                        <button
                          onClick={() => handleVerifyToggle(u)}
                          className={`p-2 rounded-lg transition-colors ${
                            u.is_verified
                              ? 'text-blue-400 bg-blue-500/10'
                              : 'text-slate-400 hover:text-blue-400 hover:bg-blue-500/10'
                          }`}
                          title={u.is_verified ? 'Revoke Verification' : 'Verify User'}
                        >
                          <UserCheck className="w-4 h-4" />
                        </button>

                        {/* Ban / Unban */}
                        {u.is_banned ? (
                          <button
                            onClick={() => handleUnban(u)}
                            className="p-2 text-emerald-400 hover:bg-emerald-500/10 rounded-lg transition-colors"
                            title="Unban User"
                          >
                            <CheckCircle2 className="w-4 h-4" />
                          </button>
                        ) : (
                          <button
                            onClick={() => setSelectedUserForBan(u)}
                            className="p-2 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-lg transition-colors"
                            title="Ban User"
                          >
                            <Ban className="w-4 h-4" />
                          </button>
                        )}

                        {/* Delete User */}
                        <button
                          onClick={() => handleDeleteUser(u)}
                          className="p-2 text-slate-400 hover:text-rose-500 hover:bg-rose-500/10 rounded-lg transition-colors"
                          title="Delete Account"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>

        {/* Pagination Footer */}
        <div className="p-4 border-t border-[#1E1E3A] bg-[#0A0A0F]/40 flex items-center justify-between text-xs text-slate-400">
          <div>
            Showing {users.length} of {total} users
          </div>
          <div className="flex items-center gap-2">
            <button
              disabled={page <= 1}
              onClick={() => setPage(page - 1)}
              className="p-2 border border-[#1E1E3A] rounded-lg disabled:opacity-30 hover:bg-[#14142A]"
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <span>
              Page {page} of {totalPages || 1}
            </span>
            <button
              disabled={page >= totalPages}
              onClick={() => setPage(page + 1)}
              className="p-2 border border-[#1E1E3A] rounded-lg disabled:opacity-30 hover:bg-[#14142A]"
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>

      {/* Ban Modal */}
      {selectedUserForBan && (
        <div className="fixed inset-0 bg-black/70 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 max-w-md w-full shadow-2xl relative">
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-lg font-bold text-red-400 flex items-center gap-2">
                <Ban className="w-5 h-5" /> Ban User: {selectedUserForBan.username}
              </h3>
              <button
                onClick={() => setSelectedUserForBan(null)}
                className="text-slate-500 hover:text-slate-300"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-4">
              <div>
                <label className="block text-xs font-semibold text-slate-300 mb-1">Reason for Ban</label>
                <input
                  type="text"
                  value={banReason}
                  onChange={(e) => setBanReason(e.target.value)}
                  className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm px-3 py-2 rounded-xl focus:outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-300 mb-1">Duration</label>
                <select
                  value={banDuration}
                  onChange={(e) => setBanDuration(e.target.value)}
                  className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm px-3 py-2 rounded-xl focus:outline-none"
                >
                  <option value="1">1 Day</option>
                  <option value="7">7 Days</option>
                  <option value="30">30 Days</option>
                  <option value="365">1 Year</option>
                </select>
              </div>

              <div className="flex items-center justify-end gap-3 pt-4 border-t border-[#1E1E3A]">
                <button
                  onClick={() => setSelectedUserForBan(null)}
                  className="px-4 py-2 text-xs font-semibold text-slate-400 hover:text-slate-200"
                >
                  Cancel
                </button>
                <button
                  onClick={handleBanSubmit}
                  className="px-4 py-2 bg-red-600 hover:bg-red-500 text-white text-xs font-semibold rounded-xl shadow-lg shadow-red-600/20"
                >
                  Confirm Ban
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
