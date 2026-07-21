'use client';

import React, { useEffect, useState } from 'react';
import { useParams, useRouter } from 'next/navigation';
import { api } from '@/lib/api';
import { UserDetail } from '@/lib/types';
import {
  ArrowLeft,
  CheckCircle2,
  Ban,
  MapPin,
  Sparkles,
  Users as UsersIcon,
  MessageSquare,
  FileText,
  Video,
  Laptop,
} from 'lucide-react';
import toast from 'react-hot-toast';

export default function UserDetailPage() {
  const params = useParams();
  const router = useRouter();
  const userId = params.id as string;

  const [user, setUser] = useState<UserDetail | null>(null);
  const [loading, setLoading] = useState(true);

  const fetchUserDetail = async () => {
    setLoading(true);
    try {
      const res = await api.get(`/admin/users/${userId}`);
      setUser(res.data);
    } catch (err) {
      console.error('Failed to fetch user detail', err);
      toast.error('User not found');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (userId) fetchUserDetail();
  }, [userId]);

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="w-8 h-8 border-2 border-purple-500 border-t-transparent rounded-full animate-spin" />
      </div>
    );
  }

  if (!user) {
    return (
      <div className="text-center py-20">
        <p className="text-slate-400">User not found.</p>
        <button
          onClick={() => router.push('/users')}
          className="mt-4 px-4 py-2 bg-purple-600 text-white rounded-xl text-xs"
        >
          Back to Users List
        </button>
      </div>
    );
  }

  const p = user.profile;

  return (
    <div className="space-y-8 max-w-6xl mx-auto">
      {/* Back Button */}
      <button
        onClick={() => router.push('/users')}
        className="flex items-center gap-2 text-slate-400 hover:text-slate-200 text-xs font-semibold"
      >
        <ArrowLeft className="w-4 h-4" /> Back to Users Table
      </button>

      {/* User Header Profile Card */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl relative overflow-hidden">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
          <div className="flex items-center gap-5">
            <div className="w-20 h-20 rounded-2xl bg-purple-500/20 border-2 border-purple-500/40 flex items-center justify-center text-purple-300 font-bold text-2xl overflow-hidden flex-shrink-0">
              {p?.avatar_url ? (
                <img src={p.avatar_url} alt="" className="w-full h-full object-cover" />
              ) : (
                user.username[0]?.toUpperCase()
              )}
            </div>
            <div>
              <div className="flex items-center gap-3">
                <h1 className="text-2xl font-bold text-slate-100">{p?.display_name || user.username}</h1>
                {user.is_verified && <CheckCircle2 className="w-5 h-5 text-blue-400 fill-blue-400/20" />}
                {user.is_banned && (
                  <span className="px-2.5 py-0.5 rounded-full text-xs font-semibold bg-red-500/20 text-red-400 border border-red-500/30">
                    Banned
                  </span>
                )}
              </div>
              <p className="text-sm text-slate-400 mt-0.5">@{user.username}</p>
              <div className="flex items-center gap-4 mt-3 text-xs text-slate-400">
                {p?.location && (
                  <span className="flex items-center gap-1">
                    <MapPin className="w-3.5 h-3.5 text-purple-400" /> {p.location}
                  </span>
                )}
                {p?.gender && <span>Gender: {p.gender}</span>}
                <span className="capitalize px-2 py-0.5 rounded bg-purple-500/10 text-purple-400 border border-purple-500/20">
                  Role: {user.role}
                </span>
              </div>
            </div>
          </div>

          {/* User Stats Pills */}
          <div className="flex items-center gap-4 border-t md:border-t-0 md:border-l border-[#1E1E3A] pt-4 md:pt-0 md:pl-6 w-full md:w-auto">
            <div className="text-center px-4">
              <div className="text-lg font-bold text-slate-100">{p?.followers_count || 0}</div>
              <div className="text-xs text-slate-400">Followers</div>
            </div>
            <div className="text-center px-4 border-l border-[#1E1E3A]">
              <div className="text-lg font-bold text-slate-100">{p?.posts_count || 0}</div>
              <div className="text-xs text-slate-400">Posts</div>
            </div>
            <div className="text-center px-4 border-l border-[#1E1E3A]">
              <div className="text-lg font-bold text-slate-100">{user.communities_count}</div>
              <div className="text-xs text-slate-400">Communities</div>
            </div>
          </div>
        </div>
      </div>

      {/* Grid: Astrology & Bio Info */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        {/* Astrology Card */}
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-4">
            <Sparkles className="w-5 h-5 text-purple-400" /> Astrology & Match Preferences
          </h3>
          <div className="space-y-3 text-sm">
            <div className="flex justify-between py-2 border-b border-[#1E1E3A]">
              <span className="text-slate-400">Nakshatra</span>
              <span className="font-semibold text-slate-200">
                {p?.nakshatra ? `Nakshatra #${p.nakshatra}` : 'Not set'}
              </span>
            </div>
            <div className="flex justify-between py-2 border-b border-[#1E1E3A]">
              <span className="text-slate-400">Pada</span>
              <span className="font-semibold text-slate-200">{p?.pada || 'Not set'}</span>
            </div>
            <div className="flex justify-between py-2 border-b border-[#1E1E3A]">
              <span className="text-slate-400">Life Partner Match</span>
              <span className={p?.match_life_partner ? 'text-emerald-400 font-semibold' : 'text-slate-500'}>
                {p?.match_life_partner ? 'Enabled' : 'Disabled'}
              </span>
            </div>
            <div className="flex justify-between py-2 border-b border-[#1E1E3A]">
              <span className="text-slate-400">Business Match</span>
              <span className={p?.match_business_partner ? 'text-emerald-400 font-semibold' : 'text-slate-500'}>
                {p?.match_business_partner ? 'Enabled' : 'Disabled'}
              </span>
            </div>
            <div className="flex justify-between py-2">
              <span className="text-slate-400">Friend Match</span>
              <span className={p?.match_friend ? 'text-emerald-400 font-semibold' : 'text-slate-500'}>
                {p?.match_friend ? 'Enabled' : 'Disabled'}
              </span>
            </div>
          </div>
        </div>

        {/* Bio & Details Card */}
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-4">
            <FileText className="w-5 h-5 text-indigo-400" /> Bio & Profile Quotes
          </h3>
          <div className="space-y-4 text-sm">
            <div>
              <label className="text-xs text-slate-500 font-semibold uppercase">Bio</label>
              <p className="text-slate-300 mt-1 italic">{p?.bio || 'No bio provided.'}</p>
            </div>
            <div>
              <label className="text-xs text-slate-500 font-semibold uppercase">Quote</label>
              <p className="text-slate-300 mt-1">{p?.quote || 'No quote set.'}</p>
            </div>
            <div className="pt-2 border-t border-[#1E1E3A] flex justify-between text-xs text-slate-400">
              <span>Conversations Count: {user.conversations_count}</span>
              <span>Joined: {new Date(user.created_at).toLocaleDateString()}</span>
            </div>
          </div>
        </div>
      </div>

      {/* User Sessions History */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
        <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-4">
          <Laptop className="w-5 h-5 text-teal-400" /> Active & Recent Login Sessions
        </h3>
        <div className="space-y-2">
          {user.sessions?.length === 0 ? (
            <p className="text-xs text-slate-500">No active login sessions recorded.</p>
          ) : (
            user.sessions?.map((s) => (
              <div key={s.id} className="flex items-center justify-between p-3 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A] text-xs">
                <div className="flex items-center gap-3">
                  <div className={`w-2 h-2 rounded-full ${s.is_active ? 'bg-emerald-400 animate-pulse' : 'bg-slate-600'}`} />
                  <div>
                    <div className="font-semibold text-slate-200">{s.device || 'Unknown Device'}</div>
                    <div className="text-slate-500">IP: {s.ip || '—'}</div>
                  </div>
                </div>
                <div className="text-right text-slate-400">
                  <div>Created: {new Date(s.created_at).toLocaleDateString()}</div>
                  <div className="text-slate-500">Expires: {new Date(s.expires_at).toLocaleDateString()}</div>
                </div>
              </div>
            ))
          )}
        </div>
      </div>
    </div>
  );
}
