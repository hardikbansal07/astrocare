'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { AdminPost, AdminReel, AdminStory, AdminReport } from '@/lib/types';
import { FileText, Video, Eye, Trash2, AlertTriangle, CheckCircle2, XCircle } from 'lucide-react';
import toast from 'react-hot-toast';

export default function ContentModerationPage() {
  const [activeTab, setActiveTab] = useState<'posts' | 'reels' | 'stories' | 'reports'>('posts');

  const [posts, setPosts] = useState<AdminPost[]>([]);
  const [reels, setReels] = useState<AdminReel[]>([]);
  const [stories, setStories] = useState<AdminStory[]>([]);
  const [reports, setReports] = useState<AdminReport[]>([]);
  const [loading, setLoading] = useState(true);

  const fetchContent = async () => {
    setLoading(true);
    try {
      if (activeTab === 'posts') {
        const res = await api.get('/admin/posts');
        setPosts(res.data.posts);
      } else if (activeTab === 'reels') {
        const res = await api.get('/admin/reels');
        setReels(res.data.reels);
      } else if (activeTab === 'stories') {
        const res = await api.get('/admin/stories');
        setStories(res.data.stories);
      } else if (activeTab === 'reports') {
        const res = await api.get('/admin/reports');
        setReports(res.data.reports);
      }
    } catch (err) {
      console.error('Failed to fetch content', err);
      toast.error('Failed to load content');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchContent();
  }, [activeTab]);

  const handleDeletePost = async (id: string) => {
    if (!confirm('Are you sure you want to delete this post?')) return;
    try {
      await api.delete(`/admin/posts/${id}`);
      toast.success('Post deleted');
      fetchContent();
    } catch (err) {
      toast.error('Failed to delete post');
    }
  };

  const handleDeleteReel = async (id: string) => {
    if (!confirm('Are you sure you want to delete this reel?')) return;
    try {
      await api.delete(`/admin/reels/${id}`);
      toast.success('Reel deleted');
      fetchContent();
    } catch (err) {
      toast.error('Failed to delete reel');
    }
  };

  const handleDeleteStory = async (id: string) => {
    if (!confirm('Are you sure you want to delete this story?')) return;
    try {
      await api.delete(`/admin/stories/${id}`);
      toast.success('Story deleted');
      fetchContent();
    } catch (err) {
      toast.error('Failed to delete story');
    }
  };

  const handleResolveReport = async (reportId: string, status: 'resolved' | 'ignored') => {
    try {
      await api.patch(`/admin/reports/${reportId}`, { status });
      toast.success(`Report marked as ${status}`);
      fetchContent();
    } catch (err) {
      toast.error('Failed to update report');
    }
  };

  return (
    <div className="space-y-6">
      {/* Tabs */}
      <div className="flex items-center gap-2 border-b border-[#1E1E3A] pb-4">
        <button
          onClick={() => setActiveTab('posts')}
          className={`px-4 py-2 rounded-xl text-xs font-semibold flex items-center gap-2 transition-colors ${
            activeTab === 'posts'
              ? 'bg-purple-600/20 text-purple-400 border border-purple-500/30'
              : 'text-slate-400 hover:text-slate-200'
          }`}
        >
          <FileText className="w-4 h-4" /> Posts Moderation
        </button>

        <button
          onClick={() => setActiveTab('reels')}
          className={`px-4 py-2 rounded-xl text-xs font-semibold flex items-center gap-2 transition-colors ${
            activeTab === 'reels'
              ? 'bg-purple-600/20 text-purple-400 border border-purple-500/30'
              : 'text-slate-400 hover:text-slate-200'
          }`}
        >
          <Video className="w-4 h-4" /> Reels Moderation
        </button>

        <button
          onClick={() => setActiveTab('stories')}
          className={`px-4 py-2 rounded-xl text-xs font-semibold flex items-center gap-2 transition-colors ${
            activeTab === 'stories'
              ? 'bg-purple-600/20 text-purple-400 border border-purple-500/30'
              : 'text-slate-400 hover:text-slate-200'
          }`}
        >
          <Eye className="w-4 h-4" /> Active Stories
        </button>

        <button
          onClick={() => setActiveTab('reports')}
          className={`px-4 py-2 rounded-xl text-xs font-semibold flex items-center gap-2 transition-colors ${
            activeTab === 'reports'
              ? 'bg-amber-500/20 text-amber-400 border border-amber-500/30'
              : 'text-slate-400 hover:text-slate-200'
          }`}
        >
          <AlertTriangle className="w-4 h-4" /> Flagged Reports
        </button>
      </div>

      {/* Content Container */}
      <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
        {loading ? (
          <div className="text-center py-12 text-slate-500">Loading content...</div>
        ) : activeTab === 'posts' ? (
          /* POSTS TAB */
          <div className="space-y-4">
            {posts.length === 0 ? (
              <div className="text-center py-12 text-slate-500">No posts found.</div>
            ) : (
              posts.map((p) => (
                <div
                  key={p.id}
                  className="p-4 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A] flex flex-col md:flex-row items-start md:items-center justify-between gap-4"
                >
                  <div className="flex items-start gap-4">
                    <div className="w-10 h-10 rounded-full bg-purple-500/20 flex items-center justify-center font-bold text-purple-300 text-sm overflow-hidden flex-shrink-0">
                      {p.creator_avatar ? (
                        <img src={p.creator_avatar} alt="" className="w-full h-full object-cover" />
                      ) : (
                        p.creator_name[0]?.toUpperCase()
                      )}
                    </div>
                    <div>
                      <div className="font-semibold text-slate-200 text-sm">{p.creator_name}</div>
                      <p className="text-sm text-slate-300 mt-1 max-w-2xl">{p.content || '[No text content]'}</p>
                      <div className="flex items-center gap-4 mt-2 text-xs text-slate-500">
                        <span>Likes: {p.likes_count}</span>
                        <span>Comments: {p.comments_count}</span>
                        <span>Type: {p.post_type}</span>
                        <span>Date: {new Date(p.created_at).toLocaleDateString()}</span>
                      </div>
                    </div>
                  </div>

                  <button
                    onClick={() => handleDeletePost(p.id)}
                    className="p-2 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-lg transition-colors flex items-center gap-1.5 text-xs font-semibold"
                  >
                    <Trash2 className="w-4 h-4" /> Delete Post
                  </button>
                </div>
              ))
            )}
          </div>
        ) : activeTab === 'reels' ? (
          /* REELS TAB */
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            {reels.length === 0 ? (
              <div className="col-span-3 text-center py-12 text-slate-500">No reels uploaded yet.</div>
            ) : (
              reels.map((r) => (
                <div key={r.id} className="p-4 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A] space-y-3">
                  <div className="aspect-video bg-black rounded-lg overflow-hidden relative border border-[#1E1E3A]">
                    {r.thumbnail_url ? (
                      <img src={r.thumbnail_url} alt="" className="w-full h-full object-cover" />
                    ) : (
                      <div className="w-full h-full flex items-center justify-center text-slate-600 text-xs">
                        No Thumbnail
                      </div>
                    )}
                  </div>
                  <div>
                    <div className="font-semibold text-slate-200 text-xs truncate">
                      {r.caption || '[No Caption]'}
                    </div>
                    <div className="text-xs text-slate-400 mt-0.5">Creator: {r.creator_name}</div>
                    <div className="flex items-center justify-between mt-2 text-xs text-slate-500">
                      <span>Views: {r.views_count}</span>
                      <span>Likes: {r.likes_count}</span>
                    </div>
                  </div>
                  <button
                    onClick={() => handleDeleteReel(r.id)}
                    className="w-full py-2 bg-red-500/10 hover:bg-red-500/20 text-red-400 border border-red-500/20 rounded-lg text-xs font-semibold transition-colors flex items-center justify-center gap-1.5"
                  >
                    <Trash2 className="w-3.5 h-3.5" /> Delete Reel
                  </button>
                </div>
              ))
            )}
          </div>
        ) : activeTab === 'stories' ? (
          /* STORIES TAB */
          <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
            {stories.length === 0 ? (
              <div className="col-span-4 text-center py-12 text-slate-500">No active stories right now.</div>
            ) : (
              stories.map((s) => (
                <div key={s.id} className="p-4 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A] space-y-3">
                  <div className="aspect-[9/16] bg-black rounded-lg overflow-hidden border border-[#1E1E3A] relative">
                    {s.media_url ? (
                      <img src={s.media_url} alt="" className="w-full h-full object-cover" />
                    ) : (
                      <div className="p-4 text-xs text-slate-300 italic">{s.content}</div>
                    )}
                  </div>
                  <div className="text-xs text-slate-400">By: {s.creator_name}</div>
                  <button
                    onClick={() => handleDeleteStory(s.id)}
                    className="w-full py-2 bg-red-500/10 hover:bg-red-500/20 text-red-400 border border-red-500/20 rounded-lg text-xs font-semibold transition-colors flex items-center justify-center gap-1.5"
                  >
                    <Trash2 className="w-3.5 h-3.5" /> Delete Story
                  </button>
                </div>
              ))
            )}
          </div>
        ) : (
          /* REPORTS TAB */
          <div className="space-y-4">
            {reports.length === 0 ? (
              <div className="text-center py-12 text-slate-500">No pending reports! All clear.</div>
            ) : (
              reports.map((rep) => (
                <div
                  key={rep.id}
                  className="p-4 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A] flex flex-col md:flex-row items-start md:items-center justify-between gap-4"
                >
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="px-2 py-0.5 rounded bg-amber-500/10 text-amber-400 text-xs font-semibold border border-amber-500/20">
                        Reason: {rep.reason}
                      </span>
                      <span className="text-xs text-slate-500">Reported by: {rep.reporter_name}</span>
                    </div>
                    <p className="text-sm text-slate-300 mt-2">
                      Post Content: "{rep.post_content || '[Deleted or Media]'}"
                    </p>
                  </div>

                  <div className="flex items-center gap-2">
                    <button
                      onClick={() => handleResolveReport(rep.id, 'resolved')}
                      className="px-3 py-1.5 bg-emerald-500/10 text-emerald-400 border border-emerald-500/20 rounded-lg text-xs font-semibold hover:bg-emerald-500/20 flex items-center gap-1"
                    >
                      <CheckCircle2 className="w-3.5 h-3.5" /> Resolve
                    </button>
                    <button
                      onClick={() => handleResolveReport(rep.id, 'ignored')}
                      className="px-3 py-1.5 bg-slate-800 text-slate-400 border border-slate-700 rounded-lg text-xs font-semibold hover:bg-slate-700 flex items-center gap-1"
                    >
                      <XCircle className="w-3.5 h-3.5" /> Ignore
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>
        )}
      </div>
    </div>
  );
}
