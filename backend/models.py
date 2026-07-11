import uuid
from sqlalchemy import Column, String, Boolean, DateTime, ForeignKey, Integer, Float, Text, Uuid
from sqlalchemy.sql import func
from database import Base

class User(Base):
    __tablename__ = "users"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    username = Column(String(30), unique=True, index=True, nullable=False)
    email = Column(String(255), unique=True, index=True, nullable=False)
    phone = Column(String(20), unique=True, nullable=True)
    password_hash = Column(Text, nullable=False)
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

class UserProfile(Base):
    __tablename__ = "user_profiles"

    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    display_name = Column(String(50), nullable=True)
    avatar_url = Column(Text, nullable=True)
    cover_url = Column(Text, nullable=True)
    bio = Column(String(160), default="")
    quote = Column(String(100), default="")
    website = Column(String(100), default="")
    location = Column(String(100), default="")
    followers_count = Column(Integer, default=0)
    following_count = Column(Integer, default=0)
    posts_count = Column(Integer, default=0)
    gender = Column(String(10), nullable=True)
    nakshatra = Column(Integer, nullable=True)
    pada = Column(Integer, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

class Follower(Base):
    __tablename__ = "followers"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    follower_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    following_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class Block(Base):
    __tablename__ = "blocks"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    blocker_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    blocked_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class Mute(Base):
    __tablename__ = "mutes"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    muter_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    muted_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class Community(Base):
    __tablename__ = "communities"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    name = Column(String(50), unique=True, nullable=False)
    slug = Column(String(60), unique=True, index=True, nullable=False)
    description = Column(Text, default="")
    avatar_url = Column(Text, nullable=True)
    banner_url = Column(Text, nullable=True)
    owner_id = Column(Uuid, ForeignKey("users.id", ondelete="RESTRICT"), nullable=False)
    rules = Column(Text, default="")
    member_count = Column(Integer, default=1)
    is_private = Column(Boolean, default=False)
    invite_code = Column(String(50), unique=True, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

class CommunityMember(Base):
    __tablename__ = "community_members"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    community_id = Column(Uuid, ForeignKey("communities.id", ondelete="CASCADE"), nullable=False)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    role = Column(String(20), default="member") # 'owner', 'admin', 'moderator', 'member'
    joined_at = Column(DateTime(timezone=True), server_default=func.now())

class Post(Base):
    __tablename__ = "posts"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    community_id = Column(Uuid, ForeignKey("communities.id", ondelete="CASCADE"), nullable=True)
    content = Column(Text, nullable=True)
    post_type = Column(String(20), nullable=False) # 'text', 'image', 'poll', 'link'
    likes_count = Column(Integer, default=0)
    comments_count = Column(Integer, default=0)
    shares_count = Column(Integer, default=0)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

class PostMedia(Base):
    __tablename__ = "post_media"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    post_id = Column(Uuid, ForeignKey("posts.id", ondelete="CASCADE"), nullable=False)
    media_url = Column(Text, nullable=False)
    media_type = Column(String(10), nullable=False) # 'image', 'video'
    order_index = Column(Integer, default=0)

class PostLike(Base):
    __tablename__ = "post_likes"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    post_id = Column(Uuid, ForeignKey("posts.id", ondelete="CASCADE"), nullable=False)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class PostComment(Base):
    __tablename__ = "post_comments"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    post_id = Column(Uuid, ForeignKey("posts.id", ondelete="CASCADE"), nullable=False)
    parent_id = Column(Uuid, ForeignKey("post_comments.id", ondelete="CASCADE"), nullable=True)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    content = Column(Text, nullable=False)
    likes_count = Column(Integer, default=0)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

class PostSave(Base):
    __tablename__ = "post_saves"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    post_id = Column(Uuid, ForeignKey("posts.id", ondelete="CASCADE"), nullable=False)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class PostReport(Base):
    __tablename__ = "post_reports"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    post_id = Column(Uuid, ForeignKey("posts.id", ondelete="CASCADE"), nullable=False)
    reporter_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    reason = Column(String(255), nullable=False)
    status = Column(String(20), default="pending") # 'pending', 'resolved', 'ignored'
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class Conversation(Base):
    __tablename__ = "conversations"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    user1_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    user2_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    last_message_id = Column(Uuid, nullable=True) # Set to ForeignKey of private_messages below if desired
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

class PrivateMessage(Base):
    __tablename__ = "private_messages"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    conversation_id = Column(Uuid, ForeignKey("conversations.id", ondelete="CASCADE"), nullable=False)
    sender_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    content = Column(Text, nullable=False)
    message_type = Column(String(20), default="text") # 'text', 'image'
    is_read = Column(Boolean, default=False)
    reactions = Column(String, default="[]")
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class CommunityChannel(Base):
    __tablename__ = "community_channels"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    community_id = Column(Uuid, ForeignKey("communities.id", ondelete="CASCADE"), nullable=False)
    name = Column(String(50), nullable=False)
    channel_type = Column(String(20), default="text") # 'text', 'voice'
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class CommunityMessage(Base):
    __tablename__ = "community_messages"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    community_id = Column(Uuid, ForeignKey("communities.id", ondelete="CASCADE"), nullable=False)
    channel_id = Column(Uuid, ForeignKey("community_channels.id", ondelete="CASCADE"), nullable=True)
    sender_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    content = Column(Text, nullable=False)
    message_type = Column(String(20), default="text")
    parent_id = Column(Uuid, ForeignKey("community_messages.id", ondelete="SET NULL"), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class Notification(Base):
    __tablename__ = "notifications"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    type = Column(String(30), nullable=False) # 'follow', 'post_like', 'comment', 'mention', 'community_invite', 'private_msg'
    sender_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    reference_id = Column(Uuid, nullable=False) # UUID of target item (post_id, comment_id, community_slug etc)
    is_read = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

class UserSession(Base):
    __tablename__ = "user_sessions"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    refresh_token = Column(Text, nullable=False)
    device_id = Column(String(255), nullable=True)
    device_name = Column(String(100), nullable=True)
    ip_address = Column(String(45), nullable=True)
    is_active = Column(Boolean, default=True)
    expires_at = Column(DateTime(timezone=True), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Story(Base):
    __tablename__ = "stories"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    media_url = Column(Text, nullable=True)
    content = Column(String(200), default="")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    expires_at = Column(DateTime(timezone=True), nullable=True)


class Reel(Base):
    __tablename__ = "reels"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    video_url = Column(Text, nullable=False)
    thumbnail_url = Column(Text, nullable=True)
    caption = Column(Text, default="")
    likes_count = Column(Integer, default=0)
    views_count = Column(Integer, default=0)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ReelLike(Base):
    __tablename__ = "reel_likes"

    id = Column(Uuid, primary_key=True, default=uuid.uuid4)
    reel_id = Column(Uuid, ForeignKey("reels.id", ondelete="CASCADE"), nullable=False)
    user_id = Column(Uuid, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

