'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { SystemHealth, SystemStats } from '@/lib/types';
import { Activity, Database, Server, RefreshCw, Cpu, CheckCircle2 } from 'lucide-react';
import toast from 'react-hot-toast';

export default function SystemMonitorPage() {
  const [health, setHealth] = useState<SystemHealth | null>(null);
  const [stats, setStats] = useState<SystemStats | null>(null);
  const [loading, setLoading] = useState(true);

  const fetchSystemData = async () => {
    setLoading(true);
    try {
      const [hRes, sRes] = await Promise.all([
        api.get('/admin/system/health'),
        api.get('/admin/system/stats'),
      ]);
      setHealth(hRes.data);
      setStats(sRes.data);
    } catch (err) {
      console.error('Failed to fetch system data', err);
      toast.error('Failed to connect to backend server');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchSystemData();
  }, []);

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="w-8 h-8 border-2 border-purple-500 border-t-transparent rounded-full animate-spin" />
      </div>
    );
  }

  return (
    <div className="space-y-8">
      {/* System Health Banner Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-5">
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-5 shadow-xl">
          <div className="flex items-center justify-between mb-2">
            <span className="text-xs font-semibold text-slate-400 uppercase">Database Health</span>
            <Database className="w-5 h-5 text-emerald-400" />
          </div>
          <div className="text-2xl font-extrabold text-emerald-400">{health?.db_ping_ms} ms</div>
          <div className="text-xs text-slate-400 mt-1">Status: {health?.db_status}</div>
        </div>

        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-5 shadow-xl">
          <div className="flex items-center justify-between mb-2">
            <span className="text-xs font-semibold text-slate-400 uppercase">WebSocket Connections</span>
            <Activity className="w-5 h-5 text-purple-400" />
          </div>
          <div className="text-2xl font-extrabold text-slate-100">{health?.active_ws_connections}</div>
          <div className="text-xs text-slate-400 mt-1">Real-time chat sockets</div>
        </div>

        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-5 shadow-xl">
          <div className="flex items-center justify-between mb-2">
            <span className="text-xs font-semibold text-slate-400 uppercase">Active JWT Sessions</span>
            <Cpu className="w-5 h-5 text-blue-400" />
          </div>
          <div className="text-2xl font-extrabold text-slate-100">{health?.active_sessions}</div>
          <div className="text-xs text-slate-400 mt-1">Authenticated tokens</div>
        </div>

        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-5 shadow-xl">
          <div className="flex items-center justify-between mb-2">
            <span className="text-xs font-semibold text-slate-400 uppercase">Environment</span>
            <Server className="w-5 h-5 text-amber-400" />
          </div>
          <div className="text-2xl font-extrabold text-slate-100 capitalize">{health?.environment}</div>
          <div className="text-xs text-slate-400 mt-1">v{health?.backend_version}</div>
        </div>
      </div>

      {/* Database Tables Row Counters Grid */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl space-y-6">
        <div className="flex items-center justify-between border-b border-[#1E1E3A] pb-4">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2">
            <Database className="w-5 h-5 text-purple-400" /> PostgreSQL Table Row Counts (Real-time DB)
          </h3>
          <button
            onClick={fetchSystemData}
            className="p-2 text-slate-400 hover:text-purple-400 hover:bg-[#14142A] rounded-lg transition-colors flex items-center gap-1.5 text-xs"
          >
            <RefreshCw className="w-4 h-4" /> Refresh Stats
          </button>
        </div>

        {stats && (
          <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-5 gap-4">
            {Object.entries(stats).map(([table, count]) => (
              <div key={table} className="p-3.5 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A]">
                <div className="text-xs text-slate-400 font-mono capitalize">{table.replace(/_/g, ' ')}</div>
                <div className="text-lg font-bold text-slate-100 mt-1">{count.toLocaleString()}</div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
