'use client';

import React, { useState } from 'react';
import { api } from '@/lib/api';
import { Bell, Send, Users, Sparkles, UserCheck } from 'lucide-react';
import toast from 'react-hot-toast';

export default function NotificationsPage() {
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [target, setTarget] = useState<'all' | 'nakshatra' | 'specific'>('all');
  const [nakshatra, setNakshatra] = useState('1');
  const [userIds, setUserId] = useState('');
  const [sending, setSending] = useState(false);

  const handleSendBroadcast = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!title || !body) {
      toast.error('Title and message body are required');
      return;
    }

    setSending(true);
    try {
      const payload: any = {
        title,
        body,
        target,
      };

      if (target === 'nakshatra') {
        payload.nakshatra = parseInt(nakshatra);
      } else if (target === 'specific') {
        payload.user_ids = userIds.split(',').map((s) => s.trim()).filter(Boolean);
      }

      const res = await api.post('/admin/notifications/broadcast', payload);
      toast.success(`Broadcast sent to ${res.data.recipients_count} users!`);
      setTitle('');
      setBody('');
    } catch (err: any) {
      toast.error(err.response?.data?.detail || 'Failed to send broadcast');
    } finally {
      setSending(false);
    }
  };

  return (
    <div className="max-w-3xl mx-auto space-y-6">
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl relative overflow-hidden">
        <div className="flex items-center gap-3 border-b border-[#1E1E3A] pb-4 mb-6">
          <div className="p-3 bg-purple-500/10 border border-purple-500/20 rounded-xl text-purple-400">
            <Bell className="w-6 h-6" />
          </div>
          <div>
            <h3 className="text-lg font-bold text-slate-100">Broadcast Push Notification</h3>
            <p className="text-xs text-slate-400">Send instant alerts or cosmic updates to mobile app users</p>
          </div>
        </div>

        <form onSubmit={handleSendBroadcast} className="space-y-5">
          {/* Notification Title */}
          <div>
            <label className="block text-xs font-semibold text-slate-300 uppercase tracking-wider mb-2">
              Notification Title
            </label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              placeholder="e.g. 🌟 Today's Cosmic Compatibility Update"
              className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm px-4 py-3 rounded-xl focus:outline-none focus:border-purple-500/50"
              required
            />
          </div>

          {/* Notification Message */}
          <div>
            <label className="block text-xs font-semibold text-slate-300 uppercase tracking-wider mb-2">
              Message Body
            </label>
            <textarea
              rows={4}
              value={body}
              onChange={(e) => setBody(e.target.value)}
              placeholder="Enter message text to display on user screens..."
              className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm p-4 rounded-xl focus:outline-none focus:border-purple-500/50"
              required
            />
          </div>

          {/* Target Selection */}
          <div>
            <label className="block text-xs font-semibold text-slate-300 uppercase tracking-wider mb-2">
              Target Audience
            </label>
            <div className="grid grid-cols-3 gap-3">
              <button
                type="button"
                onClick={() => setTarget('all')}
                className={`p-3 rounded-xl border text-xs font-semibold flex items-center justify-center gap-2 transition-all ${
                  target === 'all'
                    ? 'bg-purple-600/20 border-purple-500 text-purple-300 shadow-md'
                    : 'bg-[#0A0A0F] border-[#1E1E3A] text-slate-400 hover:text-slate-200'
                }`}
              >
                <Users className="w-4 h-4" /> All Active Users
              </button>

              <button
                type="button"
                onClick={() => setTarget('nakshatra')}
                className={`p-3 rounded-xl border text-xs font-semibold flex items-center justify-center gap-2 transition-all ${
                  target === 'nakshatra'
                    ? 'bg-purple-600/20 border-purple-500 text-purple-300 shadow-md'
                    : 'bg-[#0A0A0F] border-[#1E1E3A] text-slate-400 hover:text-slate-200'
                }`}
              >
                <Sparkles className="w-4 h-4" /> By Nakshatra
              </button>

              <button
                type="button"
                onClick={() => setTarget('specific')}
                className={`p-3 rounded-xl border text-xs font-semibold flex items-center justify-center gap-2 transition-all ${
                  target === 'specific'
                    ? 'bg-purple-600/20 border-purple-500 text-purple-300 shadow-md'
                    : 'bg-[#0A0A0F] border-[#1E1E3A] text-slate-400 hover:text-slate-200'
                }`}
              >
                <UserCheck className="w-4 h-4" /> Specific User IDs
              </button>
            </div>
          </div>

          {/* Conditional Target Options */}
          {target === 'nakshatra' && (
            <div>
              <label className="block text-xs font-semibold text-slate-300 mb-1">Select Nakshatra Number (1 to 27)</label>
              <select
                value={nakshatra}
                onChange={(e) => setNakshatra(e.target.value)}
                className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm px-3 py-2.5 rounded-xl focus:outline-none"
              >
                {Array.from({ length: 27 }, (_, i) => i + 1).map((n) => (
                  <option key={n} value={n}>
                    Nakshatra #{n}
                  </option>
                ))}
              </select>
            </div>
          )}

          {target === 'specific' && (
            <div>
              <label className="block text-xs font-semibold text-slate-300 mb-1">User UUIDs (Comma separated)</label>
              <input
                type="text"
                value={userIds}
                onChange={(e) => setUserId(e.target.value)}
                placeholder="e.g. 550e8400-e29b-41d4-a716-446655440000, 3b20..."
                className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm px-4 py-2.5 rounded-xl focus:outline-none"
              />
            </div>
          )}

          <button
            type="submit"
            disabled={sending}
            className="w-full py-3.5 bg-gradient-to-r from-purple-600 to-indigo-600 hover:from-purple-500 hover:to-indigo-500 text-white font-semibold rounded-xl transition-all flex items-center justify-center gap-2 shadow-lg shadow-purple-600/25 disabled:opacity-50"
          >
            <Send className="w-4 h-4" /> {sending ? 'Sending Push Notification...' : 'Send Broadcast Now'}
          </button>
        </form>
      </div>
    </div>
  );
}
