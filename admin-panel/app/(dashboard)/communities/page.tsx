'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { AdminCommunity, AdminCommunityMember } from '@/lib/types';
import { Globe, Users, Lock, Unlock, Trash2, RefreshCw, X, ShieldAlert } from 'lucide-react';
import toast from 'react-hot-toast';

export default function CommunitiesPage() {
  const [communities, setCommunities] = useState<AdminCommunity[]>([]);
  const [loading, setLoading] = useState(true);

  // Members modal state
  const [selectedCommunity, setSelectedCommunity] = useState<AdminCommunity | null>(null);
  const [members, setMembers] = useState<AdminCommunityMember[]>([]);
  const [loadingMembers, setLoadingMembers] = useState(false);

  const fetchCommunities = async () => {
    setLoading(true);
    try {
      const res = await api.get('/admin/communities');
      setCommunities(res.data.communities);
    } catch (err) {
      console.error('Failed to fetch communities', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchCommunities();
  }, []);

  const handleTogglePrivacy = async (c: AdminCommunity) => {
    try {
      await api.patch(`/admin/communities/${c.id}`, { is_private: !c.is_private });
      toast.success(`Community updated to ${!c.is_private ? 'Private' : 'Public'}`);
      fetchCommunities();
    } catch (err) {
      toast.error('Failed to update community');
    }
  };

  const handleRegenerateInvite = async (c: AdminCommunity) => {
    try {
      const res = await api.patch(`/admin/communities/${c.id}`, { regenerate_invite: true });
      toast.success(`New invite code generated: ${res.data.invite_code}`);
      fetchCommunities();
    } catch (err) {
      toast.error('Failed to regenerate code');
    }
  };

  const handleDeleteCommunity = async (c: AdminCommunity) => {
    if (!confirm(`Are you sure you want to delete community "${c.name}"?`)) return;
    try {
      await api.delete(`/admin/communities/${c.id}`);
      toast.success('Community deleted');
      fetchCommunities();
    } catch (err: any) {
      toast.error(err.response?.data?.detail || 'Failed to delete community');
    }
  };

  const handleViewMembers = async (c: AdminCommunity) => {
    setSelectedCommunity(c);
    setLoadingMembers(true);
    try {
      const res = await api.get(`/admin/communities/${c.id}/members`);
      setMembers(res.data.members);
    } catch (err) {
      toast.error('Failed to load members');
    } finally {
      setLoadingMembers(false);
    }
  };

  const handleRemoveMember = async (userId: string) => {
    if (!selectedCommunity) return;
    try {
      await api.delete(`/admin/communities/${selectedCommunity.id}/members/${userId}`);
      toast.success('Member removed');
      setMembers((prev) => prev.filter((m) => m.user_id !== userId));
    } catch (err) {
      toast.error('Failed to remove member');
    }
  };

  return (
    <div className="space-y-6">
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
        <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-6">
          <Globe className="w-5 h-5 text-cyan-400" /> Active Platform Communities
        </h3>

        {loading ? (
          <div className="text-center py-12 text-slate-500">Loading communities...</div>
        ) : communities.length === 0 ? (
          <div className="text-center py-12 text-slate-500">No communities created yet.</div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
            {communities.map((c) => (
              <div key={c.id} className="p-5 rounded-2xl bg-[#0A0A0F] border border-[#1E1E3A] space-y-4 shadow-lg">
                <div className="flex items-start justify-between">
                  <div className="flex items-center gap-3">
                    <div className="w-12 h-12 rounded-xl bg-cyan-500/10 border border-cyan-500/20 flex items-center justify-center font-bold text-cyan-400 text-lg">
                      {c.name[0]?.toUpperCase()}
                    </div>
                    <div>
                      <h4 className="font-bold text-slate-100 flex items-center gap-2">
                        {c.name}
                        {c.is_private ? (
                          <Lock className="w-3.5 h-3.5 text-amber-400" />
                        ) : (
                          <Unlock className="w-3.5 h-3.5 text-emerald-400" />
                        )}
                      </h4>
                      <p className="text-xs text-slate-400">Owner: {c.owner_name}</p>
                    </div>
                  </div>
                </div>

                <p className="text-xs text-slate-300 line-clamp-2">{c.description || 'No description provided.'}</p>

                <div className="flex items-center justify-between text-xs text-slate-400 pt-2 border-t border-[#1E1E3A]">
                  <div className="flex items-center gap-4">
                    <span className="flex items-center gap-1">
                      <Users className="w-3.5 h-3.5 text-cyan-400" /> {c.member_count} Members
                    </span>
                    <span>{c.channel_count} Channels</span>
                  </div>

                  {c.invite_code && (
                    <span className="px-2 py-0.5 rounded bg-purple-500/10 text-purple-300 font-mono text-[11px] border border-purple-500/20">
                      Code: {c.invite_code}
                    </span>
                  )}
                </div>

                {/* Actions */}
                <div className="flex items-center gap-2 pt-2">
                  <button
                    onClick={() => handleViewMembers(c)}
                    className="flex-1 py-2 bg-[#14142A] hover:bg-[#1E1E3A] text-slate-200 text-xs font-semibold rounded-xl border border-[#1E1E3A] transition-colors"
                  >
                    Manage Members
                  </button>

                  <button
                    onClick={() => handleTogglePrivacy(c)}
                    className="p-2 text-slate-400 hover:text-amber-400 hover:bg-amber-500/10 rounded-xl border border-[#1E1E3A]"
                    title="Toggle Privacy"
                  >
                    {c.is_private ? <Unlock className="w-4 h-4" /> : <Lock className="w-4 h-4" />}
                  </button>

                  <button
                    onClick={() => handleRegenerateInvite(c)}
                    className="p-2 text-slate-400 hover:text-purple-400 hover:bg-purple-500/10 rounded-xl border border-[#1E1E3A]"
                    title="Regenerate Invite Code"
                  >
                    <RefreshCw className="w-4 h-4" />
                  </button>

                  <button
                    onClick={() => handleDeleteCommunity(c)}
                    className="p-2 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-xl border border-[#1E1E3A]"
                    title="Delete Community"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Members Modal */}
      {selectedCommunity && (
        <div className="fixed inset-0 bg-black/70 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 max-w-lg w-full shadow-2xl relative">
            <div className="flex items-center justify-between mb-4 border-b border-[#1E1E3A] pb-3">
              <h3 className="text-base font-bold text-slate-100 flex items-center gap-2">
                <Users className="w-5 h-5 text-cyan-400" /> Members of "{selectedCommunity.name}"
              </h3>
              <button onClick={() => setSelectedCommunity(null)} className="text-slate-500 hover:text-slate-300">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-2 max-h-96 overflow-y-auto pr-1">
              {loadingMembers ? (
                <div className="text-center py-8 text-slate-500 text-xs">Loading members...</div>
              ) : members.length === 0 ? (
                <div className="text-center py-8 text-slate-500 text-xs">No members found.</div>
              ) : (
                members.map((m) => (
                  <div key={m.user_id} className="p-3 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A] flex items-center justify-between text-xs">
                    <div className="flex items-center gap-3">
                      <div className="w-8 h-8 rounded-full bg-purple-500/20 flex items-center justify-center font-bold text-purple-300">
                        {m.display_name[0]?.toUpperCase()}
                      </div>
                      <div>
                        <div className="font-semibold text-slate-200">{m.display_name}</div>
                        <div className="text-slate-500 capitalize">Role: {m.role}</div>
                      </div>
                    </div>
                    {m.role !== 'owner' && (
                      <button
                        onClick={() => handleRemoveMember(m.user_id)}
                        className="p-1.5 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-lg"
                        title="Remove Member"
                      >
                        <X className="w-4 h-4" />
                      </button>
                    )}
                  </div>
                ))
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
