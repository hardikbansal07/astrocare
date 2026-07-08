import uuid
from pydantic import BaseModel, EmailStr, HttpUrl
from typing import List, Optional
from datetime import datetime

class UserCreate(BaseModel):
    username: Optional[str] = None
    email: EmailStr
    password: str

class UserLogin(BaseModel):
    email: EmailStr
    password: str

class UserResponse(BaseModel):
    id: uuid.UUID
    username: str
    email: str
    phone: Optional[str] = None
    is_active: bool
    is_verified: bool
    created_at: datetime

    class Config:
        from_attributes = True

class UserProfileResponse(BaseModel):
    user_id: uuid.UUID
    username: str
    display_name: Optional[str] = None
    avatar_url: Optional[str] = None
    cover_url: Optional[str] = None
    bio: str
    quote: str
    website: str
    location: str
    followers_count: int
    following_count: int
    posts_count: int
    gender: Optional[str] = None
    nakshatra: Optional[int] = None
    pada: Optional[int] = None
    is_online: bool = False
    is_following: bool = False

    class Config:
        from_attributes = True

class TokenResponse(BaseModel):
    token: str
    user: UserResponse

class UserProfileUpdate(BaseModel):
    username: Optional[str] = None
    display_name: Optional[str] = None
    avatar_url: Optional[str] = None
    cover_url: Optional[str] = None
    bio: Optional[str] = None
    quote: Optional[str] = None
    website: Optional[str] = None
    location: Optional[str] = None
    gender: Optional[str] = None
    nakshatra: Optional[int] = None
    pada: Optional[int] = None

class PostCreate(BaseModel):
    content: Optional[str] = None
    community_id: Optional[uuid.UUID] = None
    post_type: str = "text" # 'text', 'image', 'poll', 'link'
    media_urls: Optional[List[str]] = None

class PostResponse(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    community_id: Optional[uuid.UUID] = None
    content: Optional[str] = None
    post_type: str
    likes_count: int
    comments_count: int
    shares_count: int
    created_at: datetime
    media_urls: Optional[List[str]] = []

    class Config:
        from_attributes = True

class CommentCreate(BaseModel):
    content: str
    parent_id: Optional[uuid.UUID] = None

class CommentResponse(BaseModel):
    id: uuid.UUID
    post_id: uuid.UUID
    parent_id: Optional[uuid.UUID] = None
    user_id: uuid.UUID
    content: str
    likes_count: int
    created_at: datetime

    class Config:
        from_attributes = True

class CommunityCreate(BaseModel):
    name: str
    slug: str
    description: Optional[str] = ""
    rules: Optional[str] = ""
    is_private: Optional[bool] = False

class CommunityResponse(BaseModel):
    id: uuid.UUID
    name: str
    slug: str
    description: str
    avatar_url: Optional[str] = None
    banner_url: Optional[str] = None
    owner_id: uuid.UUID
    rules: str
    member_count: int
    created_at: datetime
    is_private: bool = False
    invite_code: Optional[str] = None
    is_joined: bool = False

    class Config:
        from_attributes = True

class CommunityChannelCreate(BaseModel):
    name: str
    channel_type: str = "text"

class CommunityChannelResponse(BaseModel):
    id: uuid.UUID
    community_id: uuid.UUID
    name: str
    channel_type: str
    created_at: datetime

    class Config:
        from_attributes = True

class MessageCreate(BaseModel):
    receiver_id: Optional[uuid.UUID] = None
    channel_id: Optional[uuid.UUID] = None
    content: str

class MessageResponse(BaseModel):
    id: uuid.UUID
    conversation_id: uuid.UUID
    sender_id: uuid.UUID
    content: str
    message_type: str
    is_read: bool
    reactions: Optional[str] = "[]"
    created_at: datetime

    class Config:
        from_attributes = True

class ConversationResponse(BaseModel):
    id: uuid.UUID
    user1_id: uuid.UUID
    user2_id: uuid.UUID
    last_message_id: Optional[uuid.UUID] = None
    updated_at: datetime

    class Config:
        from_attributes = True

class NotificationResponse(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    type: str
    sender_id: uuid.UUID
    reference_id: uuid.UUID
    is_read: bool
    created_at: datetime

    class Config:
        from_attributes = True


class BirthDetailsRequest(BaseModel):
    name: str
    year: int
    month: int
    day: int
    hour: int
    minute: int
    city: Optional[str] = None
    country_code: Optional[str] = "IN"
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    timezone: Optional[str] = None


class BirthDetailsResponse(BaseModel):
    nakshatra: int
    pada: int
    nakshatra_name: str


class ReelResponse(BaseModel):
    id: str
    video_url: str
    thumbnail_url: str
    caption: str
    likes_count: int
    is_liked: bool = False
    creator: UserProfileResponse


class StoryCreate(BaseModel):
    content: Optional[str] = ""
    media_url: Optional[str] = None


class StoryResponse(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    media_url: Optional[str] = None
    content: Optional[str] = ""
    created_at: datetime
    creator: UserProfileResponse

    class Config:
        from_attributes = True

class CommunityMessageCreate(BaseModel):
    content: str

class CommunityMessageResponse(BaseModel):
    id: uuid.UUID
    community_id: uuid.UUID
    channel_id: Optional[uuid.UUID] = None
    sender_id: uuid.UUID
    sender_name: str
    content: str
    message_type: str
    created_at: datetime

    class Config:
        from_attributes = True



