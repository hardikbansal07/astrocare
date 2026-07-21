'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { MatchAnalyticsData } from '@/lib/types';
import { Heart, Sparkles, PieChart as PieIcon, BarChart3, Users } from 'lucide-react';
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  ResponsiveContainer,
  PieChart,
  Pie,
  Cell,
  Legend,
} from 'recharts';

const COLORS = ['#7C3AED', '#3B82F6', '#10B981', '#F59E0B', '#EC4899', '#8B5CF6'];

export default function MatchAnalyticsPage() {
  const [data, setData] = useState<MatchAnalyticsData | null>(null);
  const [loading, setLoading] = useState(true);

  const fetchAnalytics = async () => {
    setLoading(true);
    try {
      const res = await api.get('/admin/matches/analytics');
      setData(res.data);
    } catch (err) {
      console.error('Failed to fetch match analytics', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchAnalytics();
  }, []);

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="w-8 h-8 border-2 border-purple-500 border-t-transparent rounded-full animate-spin" />
      </div>
    );
  }

  const matchTypeData = [
    { name: 'Life Partner', value: data?.match_type_breakdown.life_partner || 0 },
    { name: 'Business Partner', value: data?.match_type_breakdown.business_partner || 0 },
    { name: 'Friend', value: data?.match_type_breakdown.friend || 0 },
  ];

  const astroSetupData = [
    { name: 'Astrology Configured', value: data?.astrology_setup.with_astro || 0 },
    { name: 'Missing Astrology', value: data?.astrology_setup.without_astro || 0 },
  ];

  return (
    <div className="space-y-8">
      {/* Top Overview Cards */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl flex items-center gap-4">
          <div className="p-3 bg-purple-500/10 border border-purple-500/20 rounded-xl text-purple-400">
            <Heart className="w-6 h-6" />
          </div>
          <div>
            <div className="text-2xl font-bold text-slate-100">
              {data?.match_type_breakdown.life_partner.toLocaleString()}
            </div>
            <div className="text-xs text-slate-400 font-medium">Life Partner Opt-ins</div>
          </div>
        </div>

        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl flex items-center gap-4">
          <div className="p-3 bg-blue-500/10 border border-blue-500/20 rounded-xl text-blue-400">
            <Users className="w-6 h-6" />
          </div>
          <div>
            <div className="text-2xl font-bold text-slate-100">
              {data?.match_type_breakdown.business_partner.toLocaleString()}
            </div>
            <div className="text-xs text-slate-400 font-medium">Business Match Opt-ins</div>
          </div>
        </div>

        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl flex items-center gap-4">
          <div className="p-3 bg-emerald-500/10 border border-emerald-500/20 rounded-xl text-emerald-400">
            <Sparkles className="w-6 h-6" />
          </div>
          <div>
            <div className="text-2xl font-bold text-slate-100">
              {data?.astrology_setup.with_astro.toLocaleString()}
            </div>
            <div className="text-xs text-slate-400 font-medium">Nakshatra Configured Users</div>
          </div>
        </div>
      </div>

      {/* Grid: Charts */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Top 10 Nakshatras Bar Chart */}
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-6">
            <BarChart3 className="w-5 h-5 text-purple-400" /> Top 10 User Nakshatras Breakdown
          </h3>
          <div className="h-72 w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={data?.nakshatra_distribution || []}>
                <CartesianGrid strokeDasharray="3 3" stroke="#1E1E3A" />
                <XAxis dataKey="nakshatra" stroke="#64748B" fontSize={12} tickFormatter={(v) => `N#${v}`} />
                <YAxis stroke="#64748B" fontSize={12} allowDecimals={false} />
                <Tooltip
                  contentStyle={{ backgroundColor: '#0F0F1A', borderColor: '#1E1E3A', borderRadius: '12px' }}
                />
                <Bar dataKey="count" fill="#7C3AED" radius={[6, 6, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>

        {/* Match Type Distribution Pie */}
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-6">
            <PieIcon className="w-5 h-5 text-pink-400" /> Match Preferences Ratio
          </h3>
          <div className="h-72 w-full flex items-center justify-center">
            <ResponsiveContainer width="100%" height="100%">
              <PieChart>
                <Pie
                  data={matchTypeData}
                  cx="50%"
                  cy="50%"
                  innerRadius={60}
                  outerRadius={100}
                  paddingAngle={5}
                  dataKey="value"
                >
                  {matchTypeData.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={COLORS[index % COLORS.length]} />
                  ))}
                </Pie>
                <Tooltip
                  contentStyle={{ backgroundColor: '#0F0F1A', borderColor: '#1E1E3A', borderRadius: '12px' }}
                />
                <Legend formatter={(value) => <span className="text-slate-300 text-xs">{value}</span>} />
              </PieChart>
            </ResponsiveContainer>
          </div>
        </div>
      </div>
    </div>
  );
}
