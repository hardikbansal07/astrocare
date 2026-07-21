'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { DashboardOverview } from '@/lib/types';
import {
  Users,
  UserCheck,
  UserX,
  FileText,
  Video,
  MessageSquare,
  Globe,
  AlertTriangle,
  TrendingUp,
  Activity,
} from 'lucide-react';
import {
  AreaChart,
  Area,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  ResponsiveContainer,
} from 'recharts';

export default function OverviewPage() {
  const [stats, setStats] = useState<DashboardOverview | null>(null);
  const [loading, setLoading] = useState(true);

  const fetchStats = async () => {
    setLoading(true);
    try {
      const res = await api.get('/admin/stats/overview');
      setStats(res.data);
    } catch (err) {
      console.error('Failed to fetch overview stats', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchStats();
  }, []);

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="w-8 h-8 border-2 border-purple-500 border-t-transparent rounded-full animate-spin" />
      </div>
    );
  }

  const statCards = [
    {
      title: 'Total Users',
      value: stats?.total_users || 0,
      icon: Users,
      color: 'from-purple-500/20 to-indigo-500/20 text-purple-400 border-purple-500/30',
      subtext: `+${stats?.new_users_today || 0} today`,
    },
    {
      title: 'Online Right Now',
      value: stats?.online_now || 0,
      icon: Activity,
      color: 'from-emerald-500/20 to-teal-500/20 text-emerald-400 border-emerald-500/30',
      subtext: 'Active sessions',
    },
    {
      title: 'Verified Users',
      value: stats?.verified_users || 0,
      icon: UserCheck,
      color: 'from-blue-500/20 to-cyan-500/20 text-blue-400 border-blue-500/30',
      subtext: 'Blue tick verified',
    },
    {
      title: 'Banned Accounts',
      value: stats?.banned_users || 0,
      icon: UserX,
      color: 'from-red-500/20 to-rose-500/20 text-red-400 border-red-500/30',
      subtext: 'Restricted access',
    },
    {
      title: 'Total Posts',
      value: stats?.total_posts || 0,
      icon: FileText,
      color: 'from-amber-500/20 to-orange-500/20 text-amber-400 border-amber-500/30',
      subtext: 'User posts created',
    },
    {
      title: 'Total Reels',
      value: stats?.total_reels || 0,
      icon: Video,
      color: 'from-pink-500/20 to-rose-500/20 text-pink-400 border-pink-500/30',
      subtext: 'Short video uploads',
    },
    {
      title: 'Messages Today',
      value: stats?.messages_today || 0,
      icon: MessageSquare,
      color: 'from-violet-500/20 to-purple-500/20 text-violet-400 border-violet-500/30',
      subtext: `Total: ${stats?.total_messages || 0}`,
    },
    {
      title: 'Communities',
      value: stats?.total_communities || 0,
      icon: Globe,
      color: 'from-cyan-500/20 to-blue-500/20 text-cyan-400 border-cyan-500/30',
      subtext: 'Active groups',
    },
  ];

  return (
    <div className="space-y-8">
      {/* Pending Reports Banner if any */}
      {(stats?.pending_reports || 0) > 0 && (
        <div className="bg-amber-500/10 border border-amber-500/30 rounded-2xl p-4 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <AlertTriangle className="w-6 h-6 text-amber-400" />
            <div>
              <h4 className="font-semibold text-amber-300">Action Required: Pending Content Reports</h4>
              <p className="text-xs text-amber-400/80">
                There are {stats?.pending_reports} reported posts waiting for moderator review.
              </p>
            </div>
          </div>
          <a
            href="/content"
            className="px-4 py-2 bg-amber-500 text-slate-950 font-semibold text-xs rounded-xl hover:bg-amber-400 transition-colors"
          >
            Review Now
          </a>
        </div>
      )}

      {/* Grid of 8 Stat Cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-5">
        {statCards.map((card, idx) => {
          const Icon = card.icon;
          return (
            <div
              key={idx}
              className={`bg-gradient-to-br ${card.color} border bg-[#0F0F1A] rounded-2xl p-5 shadow-lg relative overflow-hidden`}
            >
              <div className="flex items-center justify-between mb-3">
                <span className="text-xs font-semibold uppercase tracking-wider text-slate-400">
                  {card.title}
                </span>
                <div className="p-2.5 rounded-xl bg-black/20 backdrop-blur-sm">
                  <Icon className="w-5 h-5" />
                </div>
              </div>
              <div className="text-3xl font-extrabold text-slate-100">{card.value.toLocaleString()}</div>
              <div className="text-xs text-slate-400 mt-1 font-medium">{card.subtext}</div>
            </div>
          );
        })}
      </div>

      {/* Main Analytics Chart: Daily Signups */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
        <div className="flex items-center justify-between mb-6">
          <div>
            <h3 className="text-lg font-bold text-slate-100 flex items-center gap-2">
              <TrendingUp className="w-5 h-5 text-purple-400" />
              New User Signups Growth (Last 7 Days)
            </h3>
            <p className="text-xs text-slate-400">Daily registration trend across mobile app</p>
          </div>
        </div>

        <div className="h-72 w-full">
          {stats?.daily_signups && stats.daily_signups.length > 0 ? (
            <ResponsiveContainer width="100%" height="100%">
              <AreaChart data={stats.daily_signups}>
                <defs>
                  <linearGradient id="colorCount" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="#7C3AED" stopOpacity={0.8} />
                    <stop offset="95%" stopColor="#7C3AED" stopOpacity={0} />
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" stroke="#1E1E3A" />
                <XAxis dataKey="date" stroke="#64748B" fontSize={12} />
                <YAxis stroke="#64748B" fontSize={12} allowDecimals={false} />
                <Tooltip
                  contentStyle={{
                    backgroundColor: '#0F0F1A',
                    borderColor: '#1E1E3A',
                    borderRadius: '12px',
                    color: '#F1F5F9',
                  }}
                />
                <Area type="monotone" dataKey="count" stroke="#7C3AED" strokeWidth={3} fillOpacity={1} fill="url(#colorCount)" />
              </AreaChart>
            </ResponsiveContainer>
          ) : (
            <div className="flex items-center justify-center h-full text-slate-500 text-sm">
              No registration data logged for the last 7 days yet.
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
