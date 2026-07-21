export interface AdminUser {
  id: string;
  username: string;
  display_name: string;
  avatar_url: string | null;
  gender: string | null;
  nakshatra: number | null;
  pada: number | null;
  location: string;
  followers_count: number;
  posts_count: number;
  role: 'user' | 'moderator' | 'admin' | 'superadmin';
  is_active: boolean;
  is_verified: boolean;
  is_banned: boolean;
  ban_reason?: string | null;
  ban_until?: string | null;
  match_life_partner: boolean;
  match_business_partner: boolean;
  match_friend: boolean;
  created_at: string;
}

export interface UserDetail extends AdminUser {
  profile?: {
    display_name: string;
    avatar_url: string | null;
    cover_url: string | null;
    bio: string;
    quote: string;
    location: string;
    gender: string | null;
    nakshatra: number | null;
    pada: number | null;
    followers_count: number;
    following_count: number;
    posts_count: number;
    match_life_partner: boolean;
    match_business_partner: boolean;
    match_friend: boolean;
  };
  recent_posts: {
    id: string;
    content: string;
    type: string;
    likes: number;
    created_at: string;
  }[];
  recent_reels: {
    id: string;
    caption: string;
    views: number;
    likes: number;
    thumbnail_url: string | null;
  }[];
  sessions: {
    id: string;
    device: string | null;
    ip: string | null;
    is_active: boolean;
    created_at: string;
    expires_at: string;
  }[];
  communities_count: number;
  conversations_count: number;
}

export interface DashboardOverview {
  total_users: number;
  new_users_today: number;
  online_now: number;
  verified_users: number;
  banned_users: number;
  total_posts: number;
  total_reels: number;
  total_stories: number;
  total_communities: number;
  total_messages: number;
  messages_today: number;
  pending_reports: number;
  total_calls: number;
  daily_signups: { date: string; count: number }[];
}

export interface MatchAnalyticsData {
  nakshatra_distribution: { nakshatra: number; count: number }[];
  match_type_breakdown: {
    life_partner: number;
    business_partner: number;
    friend: number;
  };
  gender_distribution: { gender: string; count: number }[];
  astrology_setup: {
    with_astro: number;
    without_astro: number;
  };
}

export interface AdminPost {
  id: string;
  user_id: string;
  creator_name: string;
  creator_avatar: string | null;
  content: string;
  post_type: string;
  likes_count: number;
  comments_count: number;
  media_urls: string[];
  pending_reports: number;
  created_at: string;
}

export interface AdminReel {
  id: string;
  user_id: string;
  creator_name: string;
  creator_avatar: string | null;
  thumbnail_url: string | null;
  caption: string;
  views_count: number;
  likes_count: number;
  created_at: string;
}

export interface AdminStory {
  id: string;
  user_id: string;
  creator_name: string;
  creator_avatar: string | null;
  media_url: string | null;
  content: string;
  expires_at: string | null;
  created_at: string;
}

export interface AdminReport {
  id: string;
  post_id: string;
  post_content: string | null;
  post_type: string | null;
  reporter_id: string;
  reporter_name: string;
  reason: string;
  status: 'pending' | 'resolved' | 'ignored';
  created_at: string;
}

export interface AdminConversation {
  id: string;
  user1: { id: string; name: string };
  user2: { id: string; name: string };
  message_count: number;
  updated_at: string;
}

export interface AdminMessage {
  id: string;
  sender_id: string;
  content: string;
  type: string;
  is_read: boolean;
  created_at: string;
}

export interface AdminCommunity {
  id: string;
  name: string;
  slug: string;
  description: string;
  avatar_url: string | null;
  owner_id: string;
  owner_name: string;
  member_count: number;
  is_private: boolean;
  invite_code: string | null;
  channel_count: number;
  created_at: string;
}

export interface AdminCommunityMember {
  user_id: string;
  role: string;
  display_name: string;
  avatar_url: string | null;
  joined_at: string;
}

export interface AstroConfig {
  guna_weights: {
    varna: number;
    vasya: number;
    tara: number;
    yoni: number;
    graha_maitri: number;
    gana: number;
    bhakoot: number;
    nadi: number;
  };
  match_thresholds: {
    life_partner: number;
    business_partner: number;
    friend: number;
  };
  feature_flags: {
    discover_enabled: boolean;
    reels_upload_enabled: boolean;
    community_creation_enabled: boolean;
    maintenance_mode: boolean;
    astrology_setup_required: boolean;
  };
}

export interface SystemHealth {
  db_status: string;
  db_ping_ms: number;
  active_ws_connections: number;
  active_sessions: number;
  backend_version: string;
  environment: string;
}

export interface SystemStats {
  users: number;
  user_profiles: number;
  posts: number;
  post_media: number;
  post_likes: number;
  post_comments: number;
  post_reports: number;
  reels: number;
  stories: number;
  highlights: number;
  conversations: number;
  private_messages: number;
  communities: number;
  community_members: number;
  community_channels: number;
  community_messages: number;
  notifications: number;
  user_sessions: number;
  call_logs: number;
  followers: number;
}
