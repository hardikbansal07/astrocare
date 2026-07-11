import json
import os
import uuid
import urllib.request
import urllib.error
import ssl
from fastapi import FastAPI, Depends, HTTPException, status, WebSocket, WebSocketDisconnect, UploadFile, File, Form, Request
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.orm import Session
from datetime import datetime
from typing import List, Dict, Optional

# Database, Models & Config
from database import engine, get_db, Base
from config import settings
import models
import schemas
import auth
import matching

# Create database tables automatically
Base.metadata.create_all(bind=engine)

def run_database_migrations():
    db = next(get_db())
    try:
        db.execute(text("SELECT is_private FROM communities LIMIT 1"))
    except Exception:
        print("Migration: Adding is_private and invite_code columns to communities table")
        db.rollback()
        try:
            db.execute(text("ALTER TABLE communities ADD COLUMN is_private BOOLEAN DEFAULT FALSE"))
            db.execute(text("ALTER TABLE communities ADD COLUMN invite_code VARCHAR(50)"))
            db.commit()
            print("Migration completed successfully")
        except Exception as err:
            print(f"Migration failed: {err}")
            db.rollback()
            
    # Add reactions to private_messages migration
    try:
        db.execute(text("SELECT reactions FROM private_messages LIMIT 1"))
    except Exception:
        print("Migration: Adding reactions column to private_messages table")
        db.rollback()
        try:
            db.execute(text("ALTER TABLE private_messages ADD COLUMN reactions TEXT DEFAULT '[]'"))
            db.commit()
            print("Migration private_messages reactions completed successfully")
        except Exception as err:
            print(f"Migration reactions failed: {err}")
            db.rollback()
    finally:
        db.close()

run_database_migrations()

app = FastAPI(title="AstroCare Production Backend Gateway", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Mount static upload folder for reels
os.makedirs("data/uploads/reels", exist_ok=True)
app.mount("/api/v1/uploads", StaticFiles(directory="data/uploads"), name="uploads")

# ----------------- Database Seeding -----------------
@app.on_event("startup")
def seed_database():
    print("Startup seed_database called!")
    db = next(get_db())
    try:
        # Force clear database disabled by default to preserve user data
        if False:  # Only enable when explicitly requested
            try:
                print("Force resetting database as requested by environment flag...")
                db.query(models.PrivateMessage).delete()
                db.query(models.Conversation).delete()
                db.query(models.Follower).delete()
                db.query(models.Block).delete()
                db.query(models.Mute).delete()
                db.query(models.PostLike).delete()
                db.query(models.PostComment).delete()
                db.query(models.PostSave).delete()
                db.query(models.PostReport).delete()
                db.query(models.PostMedia).delete()
                db.query(models.Post).delete()
                db.query(models.CommunityMessage).delete()
                db.query(models.CommunityChannel).delete()
                db.query(models.CommunityMember).delete()
                db.query(models.Community).delete()
                db.query(models.Notification).delete()
                db.query(models.UserSession).delete()
                db.query(models.Story).delete()
                
                system_owner = db.query(models.User).filter(models.User.username == "system").first()
                if system_owner:
                    db.query(models.UserProfile).filter(models.UserProfile.user_id != system_owner.id).delete()
                    db.query(models.User).filter(models.User.username != "system").delete()
                else:
                    db.query(models.UserProfile).delete()
                    db.query(models.User).delete()
                db.commit()
                print("Database cleared successfully via environment flag!")
            except Exception as reset_err:
                print(f"Error resetting database: {reset_err}")
                db.rollback()

        # Seed Communities & System Owner
        if db.query(models.Community).count() == 0:
            system_owner = db.query(models.User).filter(models.User.username == "system").first()
            if not system_owner:
                system_owner = models.User(
                    username="system",
                    email="system@astrocare.com",
                    password_hash=auth.get_password_hash("sysadmin123"),
                    is_active=True,
                    is_verified=True
                )
                db.add(system_owner)
                db.commit()
                db.refresh(system_owner)

            default_communities = [
                models.Community(name="Design Hub", slug="design-hub", description="Artists, designers & creators uniting to inspire", owner_id=system_owner.id),
                models.Community(name="Tech Minds", slug="tech-minds", description="Geeks, developers and technology enthusiasts", owner_id=system_owner.id),
                models.Community(name="Music Lounge", slug="music-lounge", description="Share your tunes and discover new rhythms", owner_id=system_owner.id),
                models.Community(name="Fitness Warriors", slug="fitness-warriors", description="Health, gym and fitness motivation", owner_id=system_owner.id),
                models.Community(name="Art Studio", slug="art-studio", description="Fine arts, sketching and paintings gallery", owner_id=system_owner.id),
                models.Community(name="Wanderlust", slug="wanderlust", description="Travel logs, photos and destination tips", owner_id=system_owner.id)
            ]
            db.add_all(default_communities)
            db.commit()

        # Seed Users (Automatically seed if Priya is missing to enable matching and reels)
        if db.query(models.User).filter(models.User.username == "priya").first() is None:
            mock_password = auth.get_password_hash("password123")
            seeded_users = [
                ("priya", "priya@astrocare.com", "Priya Sharma", "Designer -> Product Thinker. I love clean lines and clear ideas.", "Mumbai", "Design, Photography, Travel", "I create. I think. I develop.", "P", "Female", 4, 2),
                ("zara", "zara@astrocare.com", "Zara Khan", "Freelance artist & illustrator. Exploring street food.", "Delhi", "Art, Travel, Photography", "Paint your own sky.", "Z", "Female", 8, 1),
                ("rohan", "rohan@astrocare.com", "Rohan Verma", "Acoustic guitarist and record collector. Music is life.", "Chennai", "Music, Art, Design", "Where words fail, music speaks.", "R", "Male", 12, 3),
                ("ananya", "ananya@astrocare.com", "Ananya Patel", "Yoga instructor & nutritionist. Living a conscious lifestyle.", "Ahmedabad", "Health, Travel, Fitness", "Healthy mind in a body.", "A", "Female", 16, 2),
                ("arjun", "arjun@astrocare.com", "Arjun Mehta", "Software engineer. AI researcher. Coffee enthusiast.", "Bangalore", "Technology, Gaming, Tech", "Code is poetry.", "M", "Male", 20, 4),
                ("dev", "dev@astrocare.com", "Dev Kapoor", "Business developer & startup mentor. Weekend hiker.", "Hyderabad", "Business, Travel, Tech", "Dream big, hustle harder.", "D", "Male", 24, 1)
            ]

            for username, email, name, bio, location, interests, quote, avatar, gender, nakshatra, pada in seeded_users:
                # Check if user already exists before seeding
                existing_user = db.query(models.User).filter((models.User.username == username) | (models.User.email == email)).first()
                if existing_user:
                    continue

                u = models.User(username=username, email=email, password_hash=mock_password, is_verified=True)
                db.add(u)
                db.commit()
                db.refresh(u)

                prof = models.UserProfile(
                    user_id=u.id,
                    display_name=name,
                    bio=bio,
                    location=location,
                    quote=quote,
                    avatar_url=avatar,
                    gender=gender,
                    nakshatra=nakshatra,
                    pada=pada,
                    website="https://astrocare.com"
                )
                db.add(prof)
                db.commit()

                # Seed a default story for this user (active for 7 days for local testing)
                from datetime import timedelta
                expires = datetime.utcnow() + timedelta(days=7)
                story_contents = {
                    "priya": "Designing the new UI layout today! 🎨✨",
                    "zara": "Painting your own sky. Let your dreams fly! ☁️🌸",
                    "rohan": "Acoustic vibes on a Saturday afternoon 🎸🎶",
                    "ananya": "Healthy mind starts with a healthy morning routine! 🧘‍♀️🥗",
                    "arjun": "Compiling code and drinking coffee... ☕💻",
                    "dev": "Hustling hard this weekend for the new launch! 🚀📈"
                }
                story_content = story_contents.get(username, "Hello AstroCare! 👋")
                story = models.Story(
                    user_id=u.id,
                    content=story_content,
                    media_url=f"https://picsum.photos/seed/story_{username}/400/800",
                    expires_at=expires
                )

        # Seed stories for existing mock users if stories table is empty
        if db.query(models.Story).count() == 0:
            from datetime import timedelta
            expires = datetime.utcnow() + timedelta(days=7)
            story_contents = {
                "priya": [
                    ("Designing the new UI layout today! 🎨✨", "https://picsum.photos/seed/story_priya_1/400/800"),
                    ("Taking a quick coffee break! ☕", "https://picsum.photos/seed/story_priya_2/400/800"),
                ],
                "zara": [
                    ("Painting your own sky. Let your dreams fly! ☁️🌸", "https://picsum.photos/seed/story_zara_1/400/800"),
                    ("Look at this beautiful sunset...", "https://picsum.photos/seed/story_zara_2/400/800"),
                ],
                "rohan": [("Acoustic vibes on a Saturday afternoon 🎸🎶", "https://picsum.photos/seed/story_rohan/400/800")],
                "ananya": [("Healthy mind starts with a healthy morning routine! 🧘‍♀️🥗", "https://picsum.photos/seed/story_ananya/400/800")],
                "arjun": [("Compiling code and drinking coffee... ☕💻", "https://picsum.photos/seed/story_arjun/400/800")],
                "dev": [("Hustling hard this weekend for the new launch! 🚀📈", "https://picsum.photos/seed/story_dev/400/800")]
            }
            for username, stories_list in story_contents.items():
                u = db.query(models.User).filter(models.User.username == username).first()
                if u:
                    for idx, (content, media_url) in enumerate(stories_list):
                        story = models.Story(
                            user_id=u.id,
                            content=content,
                            media_url=media_url,
                            expires_at=expires
                        )
                        db.add(story)
            db.commit()

        # Seed posts for existing mock users if posts table is empty
        if db.query(models.Post).count() == 0:
            print("Seeding default posts for mock users...")
            mock_posts = {
                "priya": [
                    ("My design workspace for the day! Loving the natural light. ☀️📐", "https://picsum.photos/seed/post_priya_1/600/600"),
                    ("Minimalist wireframes. Clear minds build clear products. 🖥️✨", "https://picsum.photos/seed/post_priya_2/600/600")
                ],
                "zara": [
                    ("Working on a new watercolor painting. Flowers in bloom. 🌸🎨", "https://picsum.photos/seed/post_zara_1/600/600")
                ],
                "rohan": [
                    ("New guitar strings arrived! Time to tune up. 🎸🎙️", "https://picsum.photos/seed/post_rohan_1/600/600")
                ],
                "ananya": [
                    ("Morning outdoor yoga session. Connect with your soul. 🧘‍♀️🍃", "https://picsum.photos/seed/post_ananya_1/600/600")
                ],
                "arjun": [
                    ("Setup look after updates! Ready for coding. ☕💻", "https://picsum.photos/seed/post_arjun_1/600/600")
                ],
                "dev": [
                    ("Hiking view from this weekend. Nature refreshes. ⛰️🥾", "https://picsum.photos/seed/post_dev_1/600/600")
                ]
            }
            
            for username, posts in mock_posts.items():
                u = db.query(models.User).filter(models.User.username == username).first()
                if u:
                    prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == u.id).first()
                    # Reset posts_count first to avoid duplicates/mismatch
                    if prof:
                        prof.posts_count = 0
                        db.commit()
                    for idx, (content, img_url) in enumerate(posts):
                        new_post = models.Post(
                            user_id=u.id,
                            content=content,
                            post_type="image",
                            likes_count=10 + idx * 5,
                            comments_count=2 + idx
                        )
                        db.add(new_post)
                        db.commit()
                        db.refresh(new_post)
                        
                        media = models.PostMedia(
                            post_id=new_post.id,
                            media_url=img_url,
                            media_type="image",
                            order_index=0
                        )
                        db.add(media)
                        db.commit()
                        
                        if prof:
                            prof.posts_count += 1
                            db.commit()

    except Exception as e:
        print(f"Error seeding database: {e}")
    finally:
        db.close()

# ----------------- Health Check Endpoints -----------------
@app.get("/")
@app.get("/healthz")
def health_check():
    return {"status": "ok", "timestamp": datetime.utcnow().isoformat()}

# ----------------- Security Dependencies -----------------
def get_current_user(token: str, db: Session = Depends(get_db)) -> models.User:
    user_id_str = auth.decode_access_token(token)
    if not user_id_str:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid session token")
    
    try:
        user_uuid = uuid.UUID(user_id_str)
    except ValueError:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Malformed session ID")

    user = db.query(models.User).filter(models.User.id == user_uuid).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Session user not found")
    return user

# ----------------- 1. AUTHENTICATION MODULE -----------------
@app.post("/api/v1/auth/register", response_model=schemas.TokenResponse)
def register(user_data: schemas.UserCreate, db: Session = Depends(get_db)):
    # Generate username if not specified
    uname = user_data.username
    if not uname:
        base_username = user_data.email.split("@")[0]
        # Keep only alphanumeric and underscores
        base_username = "".join(c for c in base_username if c.isalnum() or c == "_")
        uname = base_username
        # Check uniqueness and append suffix if needed
        suffix = 1
        while db.query(models.User).filter(models.User.username == uname).first():
            uname = f"{base_username}_{suffix}"
            suffix += 1

    # Validate unique constraints
    if db.query(models.User).filter(models.User.email == user_data.email).first():
        raise HTTPException(status_code=400, detail="Email is already registered")
    if db.query(models.User).filter(models.User.username == uname).first():
        raise HTTPException(status_code=400, detail="Username is already taken")
    
    # Hash password & create user
    hashed_pwd = auth.get_password_hash(user_data.password)
    new_user = models.User(username=uname, email=user_data.email, password_hash=hashed_pwd)
    db.add(new_user)
    db.commit()
    db.refresh(new_user)

    # Initialize empty profile
    new_profile = models.UserProfile(user_id=new_user.id, display_name=new_user.username)
    db.add(new_profile)
    db.commit()

    token = auth.create_access_token(new_user.id)
    return {"token": token, "user": new_user}

@app.post("/api/v1/auth/login", response_model=schemas.TokenResponse)
def login(login_data: schemas.UserLogin, db: Session = Depends(get_db)):
    user = db.query(models.User).filter(models.User.email == login_data.email).first()
    if not user:
        raise HTTPException(status_code=404, detail="Email not registered. Please register.")
    if not auth.verify_password(login_data.password, user.password_hash):
        raise HTTPException(status_code=400, detail="Incorrect password. Please try again.")
    
    token = auth.create_access_token(user.id)
    return {"token": token, "user": user}

# ----------------- 2. PROFILES & USER MODULE -----------------
@app.get("/api/v1/profiles/me", response_model=schemas.UserProfileResponse)
def get_my_profile(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if not profile:
        raise HTTPException(status_code=404, detail="Profile not found")
    setattr(profile, 'username', user.username)
    setattr(profile, 'is_online', True)
    setattr(profile, 'is_following', False)
    return profile

@app.post("/api/v1/profiles/setup", response_model=schemas.UserProfileResponse)
@app.put("/api/v1/profiles/update", response_model=schemas.UserProfileResponse)
def update_profile(profile_data: schemas.UserProfileUpdate, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if not profile:
        raise HTTPException(status_code=404, detail="Profile not found")

    if profile_data.username is not None and profile_data.username != user.username:
        cleaned_uname = "".join(c for c in profile_data.username if c.isalnum() or c == "_").lower()
        if not cleaned_uname:
            raise HTTPException(status_code=400, detail="Username cannot be empty")
        if len(cleaned_uname) < 3:
            raise HTTPException(status_code=400, detail="Username must be at least 3 characters long")
        
        # Check uniqueness
        existing_user = db.query(models.User).filter(models.User.username == cleaned_uname).first()
        if existing_user and existing_user.id != user.id:
            raise HTTPException(status_code=400, detail="Username is already taken")
        
        user.username = cleaned_uname
        db.add(user)
        db.commit()
        db.refresh(user)

    if profile_data.display_name is not None:
        profile.display_name = profile_data.display_name
    if profile_data.avatar_url is not None:
        profile.avatar_url = profile_data.avatar_url
    if profile_data.cover_url is not None:
        profile.cover_url = profile_data.cover_url
    if profile_data.bio is not None:
        profile.bio = profile_data.bio
    if profile_data.quote is not None:
        profile.quote = profile_data.quote
    if profile_data.website is not None:
        profile.website = profile_data.website
    if profile_data.location is not None:
        profile.location = profile_data.location
    if profile_data.gender is not None:
        profile.gender = profile_data.gender
    if profile_data.nakshatra is not None:
        profile.nakshatra = profile_data.nakshatra
    if profile_data.pada is not None:
        profile.pada = profile_data.pada

    db.commit()
    db.refresh(profile)
    
    setattr(profile, 'username', user.username)
    setattr(profile, 'is_online', True)
    setattr(profile, 'is_following', False)
    return profile

@app.get("/api/v1/profiles/{username}", response_model=schemas.UserProfileResponse)
def get_user_profile(username: str, token: Optional[str] = None, db: Session = Depends(get_db)):
    user = db.query(models.User).filter(models.User.username == username).first()
    if not user:
        raise HTTPException(status_code=404, detail="User account not found")
    
    profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if not profile:
        raise HTTPException(status_code=404, detail="User profile not configured")
    
    is_following = False
    if token:
        try:
            current_user = get_current_user(token, db)
            follow_record = db.query(models.Follower).filter(
                models.Follower.follower_id == current_user.id,
                models.Follower.following_id == user.id
            ).first()
            is_following = follow_record is not None
        except Exception:
            pass

    setattr(profile, 'username', user.username)
    setattr(profile, 'is_online', user.id in ws_active_registry)
    setattr(profile, 'is_following', is_following)
    return profile

@app.get("/api/v1/profiles/id/{user_id}", response_model=schemas.UserProfileResponse)
def get_user_profile_by_id(user_id: uuid.UUID, token: Optional[str] = None, db: Session = Depends(get_db)):
    user = db.query(models.User).filter(models.User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User account not found")
    
    profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if not profile:
        raise HTTPException(status_code=404, detail="User profile not configured")
    
    is_following = False
    if token:
        try:
            current_user = get_current_user(token, db)
            follow_record = db.query(models.Follower).filter(
                models.Follower.follower_id == current_user.id,
                models.Follower.following_id == user.id
            ).first()
            is_following = follow_record is not None
        except Exception:
            pass

    setattr(profile, 'username', user.username)
    setattr(profile, 'is_online', user.id in ws_active_registry)
    setattr(profile, 'is_following', is_following)
    return profile

@app.get("/api/v1/profiles/search/query", response_model=List[schemas.UserProfileResponse])
def search_profiles(query: str, token: str, db: Session = Depends(get_db)):
    current_user = get_current_user(token, db)
    users = db.query(models.User).filter(
        models.User.username.ilike(f"%{query}%"),
        models.User.id != current_user.id
    ).all()
    
    results = []
    for u in users:
        profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == u.id).first()
        if profile:
            # Check if current user is following B
            follow_record = db.query(models.Follower).filter(
                models.Follower.follower_id == current_user.id,
                models.Follower.following_id == u.id
            ).first()
            
            setattr(profile, 'username', u.username)
            setattr(profile, 'is_online', u.id in ws_active_registry)
            setattr(profile, 'is_following', follow_record is not None)
            results.append(profile)
            
    return results

@app.post("/api/v1/users/{following_id}/follow")
def follow_user(following_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    if user.id == following_id:
        raise HTTPException(status_code=400, detail="You cannot follow yourself")

    # Check already following
    existing = db.query(models.Follower).filter(
        models.Follower.follower_id == user.id,
        models.Follower.following_id == following_id
    ).first()

    if existing:
        return {"status": "already_following"}

    follow = models.Follower(follower_id=user.id, following_id=following_id)
    db.add(follow)

    # Increment follow counters
    my_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    their_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == following_id).first()
    
    if my_profile:
        my_profile.following_count += 1
    if their_profile:
        their_profile.followers_count += 1

    db.commit()
    return {"status": "following_success"}

@app.post("/api/v1/users/{following_id}/unfollow")
def unfollow_user(following_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    follow = db.query(models.Follower).filter(
        models.Follower.follower_id == user.id,
        models.Follower.following_id == following_id
    ).first()

    if not follow:
        return {"status": "not_following"}

    db.delete(follow)

    # Decrement follow counters
    my_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    their_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == following_id).first()
    
    if my_profile and my_profile.following_count > 0:
        my_profile.following_count -= 1
    if their_profile and their_profile.followers_count > 0:
        their_profile.followers_count -= 1

    db.commit()
    return {"status": "unfollow_success"}

# ----------------- 3. POSTS & FEED MODULE -----------------

def serialize_post(post, db: Session):
    media = db.query(models.PostMedia).filter(models.PostMedia.post_id == post.id).order_by(models.PostMedia.order_index.asc()).all()
    media_urls = [m.media_url for m in media]
    return {
        "id": post.id,
        "user_id": post.user_id,
        "community_id": post.community_id,
        "content": post.content,
        "post_type": post.post_type,
        "likes_count": post.likes_count,
        "comments_count": post.comments_count,
        "shares_count": post.shares_count,
        "created_at": post.created_at,
        "media_urls": media_urls
    }

@app.post("/api/v1/posts", response_model=schemas.PostResponse)
def create_post(post_data: schemas.PostCreate, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    new_post = models.Post(
        user_id=user.id,
        community_id=post_data.community_id,
        content=post_data.content,
        post_type=post_data.post_type
    )
    db.add(new_post)
    db.commit()
    db.refresh(new_post)

    # Add media files if specified
    if post_data.media_urls:
        for idx, url in enumerate(post_data.media_urls):
            media = models.PostMedia(post_id=new_post.id, media_url=url, media_type="image", order_index=idx)
            db.add(media)
        db.commit()

    # Increment post counter
    prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if prof:
        prof.posts_count += 1
        db.commit()

    return serialize_post(new_post, db)

@app.get("/api/v1/posts/{id}", response_model=schemas.PostResponse)
def get_post(id: uuid.UUID, db: Session = Depends(get_db)):
    post = db.query(models.Post).filter(models.Post.id == id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    return serialize_post(post, db)

@app.delete("/api/v1/posts/{id}")
def delete_post(id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    post = db.query(models.Post).filter(models.Post.id == id, models.Post.user_id == user.id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found or unauthorized")
    
    db.delete(post)
    
    prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if prof and prof.posts_count > 0:
        prof.posts_count -= 1

    db.commit()
    return {"status": "deleted"}

@app.post("/api/v1/posts/{id}/like")
def like_post(id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    existing = db.query(models.PostLike).filter(
        models.PostLike.post_id == id,
        models.PostLike.user_id == user.id
    ).first()

    post = db.query(models.Post).filter(models.Post.id == id).first()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")

    if existing:
        # Toggle: unlike if already liked
        db.delete(existing)
        post.likes_count = max(0, post.likes_count - 1)
        db.commit()
        return {"status": "unliked"}
    else:
        new_like = models.PostLike(post_id=id, user_id=user.id)
        db.add(new_like)
        post.likes_count += 1
        db.commit()
        return {"status": "liked"}

# ----------------- 4. FEEDS MODULE -----------------
@app.get("/api/v1/feeds/discover", response_model=List[schemas.PostResponse])
def get_discover_feed(db: Session = Depends(get_db)):
    posts = db.query(models.Post).order_by(models.Post.created_at.desc()).limit(30).all()
    return [serialize_post(p, db) for p in posts]

@app.get("/api/v1/users/{user_id}/posts", response_model=List[schemas.PostResponse])
def get_user_posts(user_id: uuid.UUID, db: Session = Depends(get_db)):
    posts = db.query(models.Post).filter(models.Post.user_id == user_id).order_by(models.Post.created_at.desc()).all()
    return [serialize_post(p, db) for p in posts]



@app.post("/api/v1/communities/{slug}/join")
def join_community(slug: str, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    
    comm = None
    try:
        comm_id = uuid.UUID(slug)
        comm = db.query(models.Community).filter(models.Community.id == comm_id).first()
    except ValueError:
        pass
        
    if not comm:
        comm = db.query(models.Community).filter(models.Community.slug == slug).first()
        
    if not comm:
        raise HTTPException(status_code=404, detail="Community not found")

    existing = db.query(models.CommunityMember).filter(
        models.CommunityMember.community_id == comm.id,
        models.CommunityMember.user_id == user.id
    ).first()

    if existing:
        # Toggle: Leave community
        if existing.role == "owner":
            raise HTTPException(status_code=400, detail="Owner cannot leave the community")
        db.delete(existing)
        comm.member_count = max(1, comm.member_count - 1)
        db.commit()
        return {"status": "left"}
    else:
        new_member = models.CommunityMember(community_id=comm.id, user_id=user.id, role="member")
        db.add(new_member)
        comm.member_count += 1
        db.commit()
        return {"status": "joined"}

# ----------------- 5. PRIVATE CHATS MODULE -----------------
@app.get("/api/v1/chats/conversations")
def get_conversations(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    conversations = db.query(models.Conversation).filter(
        (models.Conversation.user1_id == user.id) | (models.Conversation.user2_id == user.id)
    ).order_by(models.Conversation.updated_at.desc()).all()

    result = []
    for conv in conversations:
        other_user_id = conv.user2_id if conv.user1_id == user.id else conv.user1_id
        other_user = db.query(models.UserProfile).filter(models.UserProfile.user_id == other_user_id).first()
        if not other_user:
            continue
        
        # Get last message
        last_msg = db.query(models.PrivateMessage).filter(
            models.PrivateMessage.conversation_id == conv.id
        ).order_by(models.PrivateMessage.created_at.desc()).first()
        
        last_message_content = last_msg.content if last_msg else "Tap to start chatting"
        
        # Get unread count
        unread_count = db.query(models.PrivateMessage).filter(
            models.PrivateMessage.conversation_id == conv.id,
            models.PrivateMessage.sender_id == other_user_id,
            models.PrivateMessage.is_read == False
        ).count()
        
        # Check online status
        is_online = other_user_id in ws_active_registry
        
        # Get email/username from User table
        u_record = db.query(models.User).filter(models.User.id == other_user_id).first()
        email_val = u_record.email if u_record else ""
        username_val = u_record.username if u_record else ""

        result.append({
            "id": str(conv.id),
            "other_user": {
                "user_id": str(other_user.user_id),
                "display_name": other_user.display_name,
                "avatar_url": other_user.avatar_url,
                "bio": other_user.bio,
                "quote": other_user.quote,
                "location": other_user.location,
                "gender": other_user.gender,
                "nakshatra": other_user.nakshatra,
                "pada": other_user.pada,
                "interests": other_user.website,  # Website maps to interests seed in seed
                "followers_count": other_user.followers_count,
                "following_count": other_user.following_count,
                "posts_count": other_user.posts_count,
                "email": email_val,
                "username": username_val,
                "is_online": is_online
            },
            "last_message": last_message_content,
            "unread_count": unread_count,
            "is_online": is_online
        })
    return result

@app.get("/api/v1/chats/conversations/{other_user_id}/messages", response_model=List[schemas.MessageResponse])
def get_chat_history(other_user_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    
    # Locate or create conversation
    conv = db.query(models.Conversation).filter(
        ((models.Conversation.user1_id == user.id) & (models.Conversation.user2_id == other_user_id)) |
        ((models.Conversation.user1_id == other_user_id) & (models.Conversation.user2_id == user.id))
    ).first()

    if not conv:
        return []

    return db.query(models.PrivateMessage).filter(
        models.PrivateMessage.conversation_id == conv.id
    ).order_by(models.PrivateMessage.created_at.asc()).all()

# ----------------- WebSockets Real-time Gateway -----------------
# Active connections registry
ws_active_registry: Dict[uuid.UUID, WebSocket] = {}

async def broadcast_presence(user_id: uuid.UUID, status: str):
    db = next(get_db())
    try:
        conversations = db.query(models.Conversation).filter(
            (models.Conversation.user1_id == user_id) | (models.Conversation.user2_id == user_id)
        ).all()
        
        contact_ids = []
        for conv in conversations:
            contact_id = conv.user2_id if conv.user1_id == user_id else conv.user1_id
            contact_ids.append(contact_id)
            
        packet = {
            "presence_event": status,
            "user_id": str(user_id)
        }
        
        for c_id in contact_ids:
            if c_id in ws_active_registry:
                try:
                    await ws_active_registry[c_id].send_text(json.dumps(packet))
                except Exception as e:
                    print(f"Error sending presence to {c_id}: {e}")
    except Exception as e:
        print(f"Error broadcasting presence for {user_id}: {e}")
    finally:
        db.close()

@app.websocket("/ws/{user_id}")
async def websocket_gateway(websocket: WebSocket, user_id: uuid.UUID):
    await websocket.accept()
    ws_active_registry[user_id] = websocket
    await broadcast_presence(user_id, "online")

    try:
        while True:
            # Client WebSocket listener
            data = await websocket.receive_text()
            payload = json.loads(data)

            # Expected payload format: {"receiver_id": "uuid", "content": "text"}
            if payload.get("type") == "ping":
                await websocket.send_text(json.dumps({"type": "ping", "status": "pong"}))
                continue

            receiver_id_str = payload.get("receiver_id")
            if not receiver_id_str:
                continue

            if payload.get("call_event") is not None:
                receiver_uuid = uuid.UUID(receiver_id_str)
                payload["sender_id"] = str(user_id)
                if receiver_uuid in ws_active_registry:
                    await ws_active_registry[receiver_uuid].send_text(json.dumps(payload))
                continue

            # Typing indicator forwarding (no DB write)
            if payload.get("typing_event") is not None:
                receiver_uuid = uuid.UUID(receiver_id_str)
                payload["sender_id"] = str(user_id)
                if receiver_uuid in ws_active_registry:
                    await ws_active_registry[receiver_uuid].send_text(json.dumps(payload))
                continue

            # Read receipt forwarding (no DB write here; REST endpoint handles DB)
            if payload.get("read_event") is not None:
                receiver_uuid = uuid.UUID(receiver_id_str)
                payload["sender_id"] = str(user_id)
                if receiver_uuid in ws_active_registry:
                    await ws_active_registry[receiver_uuid].send_text(json.dumps(payload))
                continue

            content = payload.get("content")
            if not content:
                continue

            receiver_uuid = uuid.UUID(receiver_id_str)
            db = next(get_db())
            try:
                # Find/Create Conversation
                conv = db.query(models.Conversation).filter(
                    ((models.Conversation.user1_id == user_id) & (models.Conversation.user2_id == receiver_uuid)) |
                    ((models.Conversation.user1_id == receiver_uuid) & (models.Conversation.user2_id == user_id))
                ).first()

                if not conv:
                    conv = models.Conversation(user1_id=user_id, user2_id=receiver_uuid)
                    db.add(conv)
                    db.commit()
                    db.refresh(conv)

                # Insert Message record
                msg = models.PrivateMessage(
                    conversation_id=conv.id,
                    sender_id=user_id,
                    content=content,
                    message_type="text"
                )
                db.add(msg)
                db.commit()
                db.refresh(msg)

                # Update conversation updated_at and last_message_id
                conv.last_message_id = msg.id
                conv.updated_at = datetime.utcnow()
                db.commit()

                # Get sender display name
                sender_prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == user_id).first()
                sender_name = sender_prof.display_name if sender_prof else "Someone"

                # Build broadcast packet
                packet = {
                    "id": str(msg.id),
                    "conversation_id": str(msg.conversation_id),
                    "sender_id": str(msg.sender_id),
                    "sender_name": sender_name,
                    "content": msg.content,
                    "message_type": msg.message_type,
                    "is_read": msg.is_read,
                    "timestamp": msg.created_at.isoformat()
                }

                # Forward to receiver if active on WebSocket
                if receiver_uuid in ws_active_registry:
                    await ws_active_registry[receiver_uuid].send_text(json.dumps(packet))
                
                # Echo back to sender
                await websocket.send_text(json.dumps(packet))

            except Exception as e:
                print(f"WS database routing error: {e}")
            finally:
                db.close()

    except WebSocketDisconnect:
        pass
    except Exception as e:
        print(f"WS exception connection dropped: {e}")
    finally:
        if user_id in ws_active_registry:
            del ws_active_registry[user_id]
        await broadcast_presence(user_id, "offline")

# ----------------- NOTIFICATIONS MODULE -----------------

@app.get("/api/v1/notifications")
def get_notifications(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    notifs = db.query(models.Notification).filter(
        models.Notification.user_id == user.id
    ).order_by(models.Notification.created_at.desc()).limit(50).all()
    
    result = []
    for n in notifs:
        sender_prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == n.sender_id).first()
        sender_user = db.query(models.User).filter(models.User.id == n.sender_id).first()
        result.append({
            "id": str(n.id),
            "type": n.type,
            "sender_id": str(n.sender_id),
            "sender_name": sender_prof.display_name if sender_prof else (sender_user.username if sender_user else "User"),
            "sender_avatar": sender_prof.avatar_url if sender_prof else None,
            "reference_id": str(n.reference_id),
            "is_read": n.is_read,
            "created_at": n.created_at.isoformat() if n.created_at else datetime.utcnow().isoformat()
        })
    return result

@app.post("/api/v1/notifications/mark-all-read")
def mark_all_notifications_read(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    db.query(models.Notification).filter(
        models.Notification.user_id == user.id,
        models.Notification.is_read == False
    ).update({"is_read": True})
    db.commit()
    return {"status": "ok"}

@app.get("/api/v1/notifications/unread-count")
def get_unread_notification_count(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    count = db.query(models.Notification).filter(
        models.Notification.user_id == user.id,
        models.Notification.is_read == False
    ).count()
    return {"count": count}

# Helper to create notification
def create_notification(db: Session, user_id: uuid.UUID, notif_type: str, sender_id: uuid.UUID, reference_id: uuid.UUID):
    if user_id == sender_id:
        return  # Don't notify yourself
    try:
        notif = models.Notification(
            user_id=user_id,
            type=notif_type,
            sender_id=sender_id,
            reference_id=reference_id,
            is_read=False
        )
        db.add(notif)
        db.commit()
    except Exception as e:
        print(f"Error creating notification: {e}")
        db.rollback()

# ----------------- STORY MANAGEMENT -----------------

@app.delete("/api/v1/stories/{story_id}")
def delete_story(story_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    story = db.query(models.Story).filter(models.Story.id == story_id).first()
    if not story:
        raise HTTPException(status_code=404, detail="Story not found")
    if story.user_id != user.id:
        raise HTTPException(status_code=403, detail="Not your story")
    db.delete(story)
    db.commit()
    return {"status": "deleted"}

# ----------------- COMMUNITY MEMBERS -----------------

@app.get("/api/v1/communities/{community_id}/members")
def get_community_members(community_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    get_current_user(token, db)
    members = db.query(models.CommunityMember).filter(
        models.CommunityMember.community_id == community_id
    ).all()
    result = []
    for m in members:
        prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == m.user_id).first()
        user = db.query(models.User).filter(models.User.id == m.user_id).first()
        result.append({
            "user_id": str(m.user_id),
            "role": m.role,
            "name": prof.display_name if prof else (user.username if user else "Member"),
            "username": user.username if user else "",
            "avatar_url": prof.avatar_url if prof else None,
            "joined_at": m.joined_at.isoformat() if m.joined_at else ""
        })
    return result

# ----------------- READ RECEIPTS -----------------

@app.post("/api/v1/messages/mark-read")
def mark_messages_read(other_user_id: str, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    try:
        other_uuid = uuid.UUID(other_user_id)
        conv = db.query(models.Conversation).filter(
            ((models.Conversation.user1_id == user.id) & (models.Conversation.user2_id == other_uuid)) |
            ((models.Conversation.user1_id == other_uuid) & (models.Conversation.user2_id == user.id))
        ).first()
        if conv:
            db.query(models.PrivateMessage).filter(
                models.PrivateMessage.conversation_id == conv.id,
                models.PrivateMessage.sender_id == other_uuid,
                models.PrivateMessage.is_read == False
            ).update({"is_read": True})
            db.commit()
    except Exception as e:
        print(f"Mark read error: {e}")
    return {"status": "ok"}

# ----------------- MESSAGE REACTIONS -----------------

@app.post("/api/v1/messages/{message_id}/react")
async def react_to_message(message_id: uuid.UUID, emoji: str, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    msg = db.query(models.PrivateMessage).filter(models.PrivateMessage.id == message_id).first()
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found")
        
    import json
    try:
        reactions_list = json.loads(msg.reactions or "[]")
    except Exception:
        reactions_list = []
        
    found = False
    for r in reactions_list:
        if r.get("user_id") == str(user.id):
            if r.get("emoji") == emoji:
                reactions_list.remove(r)
            else:
                r["emoji"] = emoji
            found = True
            break
            
    if not found:
        reactions_list.append({
            "user_id": str(user.id),
            "emoji": emoji
        })
        
    msg.reactions = json.dumps(reactions_list)
    db.commit()
    db.refresh(msg)
    
    # Broadcast to other user if online
    conv = db.query(models.Conversation).filter(models.Conversation.id == msg.conversation_id).first()
    if conv:
        other_uuid = conv.user2_id if conv.user1_id == user.id else conv.user1_id
        if other_uuid in ws_active_registry:
            payload = {
                "reaction_event": True,
                "message_id": str(msg.id),
                "conversation_id": str(msg.conversation_id),
                "sender_id": str(user.id),
                "reactions": msg.reactions
            }
            try:
                await ws_active_registry[other_uuid].send_text(json.dumps(payload))
            except Exception as e:
                print(f"WS reaction send failed: {e}")
                
    return {"status": "ok", "reactions": msg.reactions}

# ----------------- AVATAR UPLOAD (Base64) -----------------

@app.post("/api/v1/upload/avatar")
def upload_avatar(token: str, data: dict, db: Session = Depends(get_db)):
    """Accept {avatar_url: 'https://...'} and update profile avatar_url"""
    user = get_current_user(token, db)
    avatar_url = data.get("avatar_url", "")
    if not avatar_url:
        raise HTTPException(status_code=400, detail="No avatar_url provided")
    prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    if prof:
        prof.avatar_url = avatar_url
        db.commit()
    return {"avatar_url": avatar_url, "status": "updated"}

@app.post("/api/v1/upload/file")
async def upload_file(
    request: Request,
    file: UploadFile = File(...),
    token: str = Form(...),
    db: Session = Depends(get_db)
):
    current_user = get_current_user(token, db)
    
    os.makedirs("data/uploads/files", exist_ok=True)
    file_ext = os.path.splitext(file.filename)[1] or ".jpg"
    filename = f"{uuid.uuid4()}{file_ext}"
    filepath = os.path.join("data", "uploads", "files", filename)
    
    with open(filepath, "wb") as buffer:
        buffer.write(await file.read())
        
    base_url = f"{request.url.scheme}://{request.url.netloc}"
    file_url = f"{base_url}/api/v1/uploads/files/{filename}"
    
    return {"url": file_url, "filename": filename, "status": "uploaded"}

# ----------------- 6. MATCHMAKING MODULE -----------------
@app.get("/api/v1/match/find")
def find_matches(token: str, match_type: str = "life_partner", db: Session = Depends(get_db)):
    current_user = get_current_user(token, db)
    current_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == current_user.id).first()
    if not current_profile:
        raise HTTPException(status_code=400, detail="Profile not configured")

    if not current_profile.nakshatra or not current_profile.pada:
        return []

    results = db.query(models.UserProfile, models.User.username).join(models.User, models.UserProfile.user_id == models.User.id).filter(models.UserProfile.user_id != current_user.id).all()
    matches = []

    for other_p, other_username in results:
        if not other_p.nakshatra or not other_p.pada:
            continue

        if match_type == "life_partner":
            if not current_profile.gender or not other_p.gender:
                continue
            cg = current_profile.gender.lower()
            og = other_p.gender.lower()
            if cg == og:
                continue
            if cg not in ["male", "female"] or og not in ["male", "female"]:
                continue

        comp_details = matching.get_match_breakdown(
            gender_a=current_profile.gender,
            nak_a=current_profile.nakshatra,
            pad_a=current_profile.pada,
            gender_b=other_p.gender,
            nak_b=other_p.nakshatra,
            pad_b=other_p.pada,
            match_type=match_type,
            id_a=str(current_user.id),
            id_b=str(other_p.user_id)
        )

        matches.append({
            "user_id": str(other_p.user_id),
            "username": other_username,
            "display_name": other_p.display_name,
            "avatar_url": other_p.avatar_url,
            "bio": other_p.bio,
            "location": other_p.location,
            "compatibility_score": comp_details["score"],
            "gender": other_p.gender,
            "nakshatra": other_p.nakshatra,
            "pada": other_p.pada,
            "interests": other_p.quote,
            "is_online": other_p.user_id in ws_active_registry
        })

    matches.sort(key=lambda x: x["compatibility_score"], reverse=True)
    return matches

@app.get("/api/v1/match/compatibility")
def get_compatibility(token: str, other_user_id: uuid.UUID, match_type: str = "life_partner", db: Session = Depends(get_db)):
    current_user = get_current_user(token, db)
    current_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == current_user.id).first()
    other_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == other_user_id).first()
    
    if not current_profile or not other_profile:
        raise HTTPException(status_code=404, detail="One or both profiles not found")

    if not current_profile.nakshatra or not current_profile.pada or not other_profile.nakshatra or not other_profile.pada:
        raise HTTPException(status_code=400, detail="Nakshatra/Pada details not set for one or both users")

    comp_details = matching.get_match_breakdown(
        gender_a=current_profile.gender,
        nak_a=current_profile.nakshatra,
        pad_a=current_profile.pada,
        gender_b=other_profile.gender,
        nak_b=other_profile.nakshatra,
        pad_b=other_profile.pada,
        match_type=match_type,
        id_a=str(current_user.id),
        id_b=str(other_user_id)
    )
    return comp_details


@app.get("/api/v1/reels", response_model=List[schemas.ReelResponse])
def get_reels(token: str, user_id: Optional[str] = None, db: Session = Depends(get_db)):
    current_user = get_current_user(token, db)
    
    # Query reels from db
    if user_id:
        try:
            user_uuid = uuid.UUID(user_id)
            reels_list = db.query(models.Reel).filter(models.Reel.user_id == user_uuid).all()
        except ValueError:
            reels_list = []
    else:
        reels_list = db.query(models.Reel).all()
    
    # If empty, auto-seed
    if not reels_list:
        default_reels = [
            ("Night walks in the neon city 🌃✨ #neon #citylife #aesthetic", "https://assets.mixkit.co/videos/preview/mixkit-girl-in-neon-sign-lit-city-street-43034-large.mp4", "priya"),
            ("Dancing to the rhythm of the neon lights 💃🔥 #dance #neonlights #vibes", "https://assets.mixkit.co/videos/preview/mixkit-woman-dancing-in-front-of-a-neon-sign-43026-large.mp4", "zara"),
            ("Chasing the infinite blue waves 🌊💙 #ocean #travel #nature", "https://assets.mixkit.co/videos/preview/mixkit-waves-breaking-in-the-ocean-1527-large.mp4", "rohan"),
            ("Finding peace in the gentle forest streams 🍃☀️ #nature #serenity #meditation", "https://assets.mixkit.co/videos/preview/mixkit-forest-stream-in-the-sunlight-529-large.mp4", "ananya"),
            ("Spring wind and yellow blooms 🌸🍃 #spring #flowers #calm", "https://assets.mixkit.co/videos/preview/mixkit-tree-with-yellow-flowers-in-wind-48865-large.mp4", "arjun"),
            ("Nature's powerful flow 💧🌲 #waterfall #adventure #explore", "https://assets.mixkit.co/videos/preview/mixkit-dramatic-waterfall-in-a-sunny-forest-43015-large.mp4", "dev")
        ]
        for cap, url, username in default_reels:
            creator_user = db.query(models.User).filter(models.User.username == username).first()
            creator_id = creator_user.id if creator_user else current_user.id
            db_reel = models.Reel(
                user_id=creator_id,
                video_url=url,
                thumbnail_url="https://picsum.photos/400/800?random=" + str(uuid.uuid4().int % 100),
                caption=cap,
                likes_count=100 + (uuid.uuid4().int % 2000),
                views_count=1000 + (uuid.uuid4().int % 5000)
            )
            db.add(db_reel)
        db.commit()
        reels_list = db.query(models.Reel).all()

    # Sort descending by created_at
    reels_list = sorted(reels_list, key=lambda x: x.created_at or datetime.now(), reverse=True)

    result = []
    for r in reels_list:
        creator_user = db.query(models.User).filter(models.User.id == r.user_id).first()
        if not creator_user:
            continue
        
        creator_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == r.user_id).first()
        if not creator_profile:
            continue

        follow_record = db.query(models.Follower).filter(
            models.Follower.follower_id == current_user.id,
            models.Follower.following_id == r.user_id
        ).first()

        # Add transient fields
        setattr(creator_profile, 'username', creator_user.username)
        setattr(creator_profile, 'is_online', creator_user.id in ws_active_registry)
        setattr(creator_profile, 'is_following', follow_record is not None)

        is_liked = db.query(models.ReelLike).filter(
            models.ReelLike.reel_id == r.id,
            models.ReelLike.user_id == current_user.id
        ).first() is not None

        result.append({
            "id": str(r.id),
            "video_url": r.video_url,
            "thumbnail_url": r.thumbnail_url or "https://picsum.photos/400/800?random=1",
            "caption": r.caption or "",
            "likes_count": r.likes_count or 0,
            "is_liked": is_liked,
            "creator": creator_profile
        })

    return result

@app.post("/api/v1/reels/upload", response_model=schemas.ReelResponse)
async def upload_reel(
    request: Request,
    token: str = Form(...),
    caption: str = Form(""),
    file: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    current_user = get_current_user(token, db)
    
    # Save the file
    file_ext = os.path.splitext(file.filename)[1] or ".mp4"
    filename = f"{uuid.uuid4()}{file_ext}"
    filepath = os.path.join("data", "uploads", "reels", filename)
    
    with open(filepath, "wb") as buffer:
        buffer.write(await file.read())
        
    base_url = f"{request.url.scheme}://{request.url.netloc}"
    video_url = f"{base_url}/api/v1/uploads/reels/{filename}"
    
    # Create reel in database
    db_reel = models.Reel(
        user_id=current_user.id,
        video_url=video_url,
        thumbnail_url="https://picsum.photos/400/800?random=" + str(uuid.uuid4().int % 100),
        caption=caption,
        likes_count=0,
        views_count=0
    )
    db.add(db_reel)
    db.commit()
    db.refresh(db_reel)
    
    creator_profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == current_user.id).first()
    setattr(creator_profile, 'username', current_user.username)
    setattr(creator_profile, 'is_online', True)
    setattr(creator_profile, 'is_following', False)
    
    return {
        "id": str(db_reel.id),
        "video_url": db_reel.video_url,
        "thumbnail_url": db_reel.thumbnail_url,
        "caption": db_reel.caption,
        "likes_count": 0,
        "is_liked": False,
        "creator": creator_profile
    }

@app.post("/api/v1/reels/{reel_id}/like")
def like_reel(reel_id: str, token: str, db: Session = Depends(get_db)):
    current_user = get_current_user(token, db)
    
    try:
        reel_uuid = uuid.UUID(reel_id)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid reel ID format")
        
    reel = db.query(models.Reel).filter(models.Reel.id == reel_uuid).first()
    if not reel:
        raise HTTPException(status_code=404, detail="Reel not found")
        
    like = db.query(models.ReelLike).filter(
        models.ReelLike.reel_id == reel_uuid,
        models.ReelLike.user_id == current_user.id
    ).first()
    
    if like:
        db.delete(like)
        reel.likes_count = max(0, (reel.likes_count or 0) - 1)
        is_liked = False
    else:
        new_like = models.ReelLike(
            reel_id=reel_uuid,
            user_id=current_user.id
        )
        db.add(new_like)
        reel.likes_count = (reel.likes_count or 0) + 1
        is_liked = True
        
    db.commit()
    return {"status": "ok", "likes_count": reel.likes_count, "is_liked": is_liked}


@app.post("/api/v1/stories", response_model=schemas.StoryResponse)
def create_story(story_data: schemas.StoryCreate, token: str, db: Session = Depends(get_db)):
    from datetime import timedelta
    current_user = get_current_user(token, db)
    
    expires = datetime.utcnow() + timedelta(days=1)
    db_story = models.Story(
        user_id=current_user.id,
        content=story_data.content,
        media_url=story_data.media_url,
        expires_at=expires
    )
    db.add(db_story)
    db.commit()
    db.refresh(db_story)
    
    profile = db.query(models.UserProfile).filter(models.UserProfile.user_id == current_user.id).first()
    if profile:
        setattr(profile, 'username', current_user.username)
        setattr(profile, 'is_online', True)
        setattr(profile, 'is_following', False)
        setattr(db_story, 'creator', profile)
        
    return db_story


@app.get("/api/v1/stories/feed", response_model=List[schemas.StoryResponse])
def get_stories_feed(token: str, db: Session = Depends(get_db)):
    current_user = get_current_user(token, db)
    
    followings = db.query(models.Follower.following_id).filter(models.Follower.follower_id == current_user.id).all()
    following_ids = [f[0] for f in followings]
    
    # We include our own user ID so we can see our own stories in the feed
    target_user_ids = following_ids + [current_user.id]
    
    now = datetime.utcnow()
    db_stories = db.query(models.Story).filter(
        models.Story.user_id.in_(target_user_ids),
        (models.Story.expires_at == None) | (models.Story.expires_at > now)
    ).order_by(models.Story.created_at.desc()).all()
    
    result = []
    for s in db_stories:
        u = db.query(models.User).filter(models.User.id == s.user_id).first()
        p = db.query(models.UserProfile).filter(models.UserProfile.user_id == s.user_id).first()
        if u and p:
            is_following = s.user_id in following_ids
            setattr(p, 'username', u.username)
            setattr(p, 'is_online', s.user_id in ws_active_registry)
            setattr(p, 'is_following', is_following)
            setattr(s, 'creator', p)
            result.append(s)
            
    return result


@app.post("/api/v1/astrology/birth-details", response_model=schemas.BirthDetailsResponse)
def get_birth_details_astrology(data: schemas.BirthDetailsRequest):
    # Call the external API: https://api.astrology-api.io/api/v3/vedic/birth-details
    api_key = settings.ASTROLOGY_API_KEY
    url = "https://api.astrology-api.io/api/v3/vedic/birth-details"
    
    headers = {
        "Content-Type": "application/json",
        "Accept": "*/*",
        "Authorization": f"Bearer {api_key}",
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    }
    
    payload = {
        "subject": {
            "name": data.name,
            "birth_data": {
                "year": data.year,
                "month": data.month,
                "day": data.day,
                "hour": data.hour,
                "minute": data.minute,
            }
        },
        "options": {
            "ayanamsa": "lahiri",
            "language": "en"
        }
    }
    
    if data.latitude is not None and data.longitude is not None and data.timezone is not None:
        payload["subject"]["birth_data"]["latitude"] = data.latitude
        payload["subject"]["birth_data"]["longitude"] = data.longitude
        payload["subject"]["birth_data"]["timezone"] = data.timezone
    else:
        payload["subject"]["birth_data"]["city"] = data.city or "Delhi"
        payload["subject"]["birth_data"]["country_code"] = data.country_code or "IN"
    
    try:
        req = urllib.request.Request(
            url, 
            data=json.dumps(payload).encode("utf-8"), 
            headers=headers, 
            method="POST"
        )
        
        # Disable strict SSL hostname/certificate checks if external service certificate issue occurs
        ctx = ssl.create_default_context()
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE
        
        with urllib.request.urlopen(req, context=ctx, timeout=10) as response:
            res_body = response.read().decode("utf-8")
            res_json = json.loads(res_body)
            
            if not res_json.get("success"):
                raise HTTPException(status_code=400, detail="External astrology API request was not successful")
            
            # Extract planet: Moon
            planets = res_json.get("data", {}).get("planets", [])
            moon_data = None
            for p in planets:
                if p.get("planet") == "Moon":
                    moon_data = p
                    break
            
            if not moon_data:
                raise HTTPException(status_code=400, detail="Moon data not found in birth chart details")
                
            nakshatra_number = moon_data.get("nakshatra_number")
            nakshatra_pada = moon_data.get("nakshatra_pada")
            nakshatra_name = moon_data.get("nakshatra")
            
            if nakshatra_number is None or nakshatra_pada is None:
                raise HTTPException(status_code=400, detail="Failed to retrieve nakshatra or pada from Moon data")
                
            return {
                "nakshatra": nakshatra_number,
                "pada": nakshatra_pada,
                "nakshatra_name": nakshatra_name
            }
            
    except urllib.error.HTTPError as e:
        error_msg = e.read().decode("utf-8")
        try:
            err_json = json.loads(error_msg)
            detail = err_json.get("message") or err_json.get("detail") or "Error from external astrology service"
        except Exception:
            detail = f"HTTP Error {e.code}: {e.reason}"
        raise HTTPException(status_code=400, detail=detail)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Internal error calling astrology service: {str(e)}")

# ----------------- 7. COMMUNITIES & CHANNELS MODULE -----------------
@app.get("/api/v1/communities", response_model=List[schemas.CommunityResponse])
def get_communities(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    joined_comm_ids = {m.community_id for m in db.query(models.CommunityMember).filter(models.CommunityMember.user_id == user.id).all()}
    
    # Query communities that are public OR where the user is already a member
    communities = db.query(models.Community).filter(
        (models.Community.is_private == False) | 
        (models.Community.id.in_(joined_comm_ids))
    ).all()
    
    for c in communities:
        setattr(c, 'is_joined', c.id in joined_comm_ids)
        
    return communities

@app.post("/api/v1/communities", response_model=schemas.CommunityResponse)
async def create_community(data: schemas.CommunityCreate, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    
    if db.query(models.Community).filter(models.Community.slug == data.slug).first():
        raise HTTPException(status_code=400, detail="Community slug already exists")
        
    import random
    import string
    random_code = ''.join(random.choices(string.ascii_lowercase + string.digits, k=8))
    
    community = models.Community(
        name=data.name,
        slug=data.slug,
        description=data.description,
        rules=data.rules,
        owner_id=user.id,
        is_private=data.is_private,
        invite_code=random_code
    )
    db.add(community)
    db.commit()
    db.refresh(community)
    
    # Auto join owner
    member = models.CommunityMember(community_id=community.id, user_id=user.id, role="owner")
    db.add(member)
    db.commit()
    
    # Auto-create General Text Chat and Lounge Voice Chat
    general = models.CommunityChannel(community_id=community.id, name="General Chat", channel_type="text")
    lounge = models.CommunityChannel(community_id=community.id, name="Lounge", channel_type="voice")
    db.add_all([general, lounge])
    db.commit()
    
    # Broadcast to all connected clients that a new public community was created
    if not community.is_private:
        event_packet = {
            "community_event": "created",
            "community": {
                "id": str(community.id),
                "name": community.name,
                "slug": community.slug,
                "description": community.description,
                "owner_id": str(community.owner_id),
                "rules": community.rules,
                "member_count": community.member_count,
                "is_private": community.is_private,
                "invite_code": community.invite_code,
                "created_at": community.created_at.isoformat() if community.created_at else datetime.utcnow().isoformat()
            }
        }
        
        # Broadcast to all online users
        for online_user_id, client_ws in list(ws_active_registry.items()):
            try:
                await client_ws.send_text(json.dumps(event_packet))
            except Exception as e:
                print(f"Error broadcasting community creation to {online_user_id}: {e}")
                
    setattr(community, 'is_joined', True)
    return community

@app.post("/api/v1/communities/join-private", response_model=schemas.CommunityResponse)
def join_private_community(invite_code: str, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    # Search for community with this invite code
    comm = db.query(models.Community).filter(models.Community.invite_code == invite_code).first()
    if not comm:
        raise HTTPException(status_code=404, detail="Invalid invite code or community not found")
        
    # Check if already a member
    existing = db.query(models.CommunityMember).filter(
        models.CommunityMember.community_id == comm.id,
        models.CommunityMember.user_id == user.id
    ).first()
    
    if not existing:
        # Join the community
        new_member = models.CommunityMember(community_id=comm.id, user_id=user.id, role="member")
        db.add(new_member)
        comm.member_count += 1
        db.commit()
        db.refresh(comm)
        
    setattr(comm, 'is_joined', True)
    return comm

@app.delete("/api/v1/communities/{community_id}")
def delete_community(community_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    community = db.query(models.Community).filter(models.Community.id == community_id).first()
    
    if not community:
        raise HTTPException(status_code=404, detail="Community not found")
        
    if community.owner_id != user.id:
        raise HTTPException(status_code=403, detail="Only the owner can delete this community")
        
    # User requested rule: Community can only be deleted if all channels are deleted first
    channels_count = db.query(models.CommunityChannel).filter(models.CommunityChannel.community_id == community_id).count()
    if channels_count > 0:
        raise HTTPException(status_code=400, detail="Please delete all channels before deleting the community")
        
    db.query(models.CommunityMessage).filter(models.CommunityMessage.community_id == community_id).delete(synchronize_session=False)
    db.query(models.CommunityMember).filter(models.CommunityMember.community_id == community_id).delete(synchronize_session=False)
    
    db.delete(community)
    db.commit()
    return {"status": "success", "message": "Community deleted"}

@app.get("/api/v1/communities/{community_id}/channels", response_model=List[schemas.CommunityChannelResponse])
def get_community_channels(community_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    get_current_user(token, db)
    return db.query(models.CommunityChannel).filter(models.CommunityChannel.community_id == community_id).all()

@app.post("/api/v1/communities/{community_id}/channels", response_model=schemas.CommunityChannelResponse)
def create_community_channel(community_id: uuid.UUID, data: schemas.CommunityChannelCreate, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    community = db.query(models.Community).filter(models.Community.id == community_id).first()
    
    if not community:
        raise HTTPException(status_code=404, detail="Community not found")
        
    if community.owner_id != user.id:
        raise HTTPException(status_code=403, detail="Only the owner can create channels")
        
    channel = models.CommunityChannel(
        community_id=community_id,
        name=data.name,
        channel_type=data.channel_type
    )
    db.add(channel)
    db.commit()
    db.refresh(channel)
    return channel

@app.delete("/api/v1/communities/channels/{channel_id}")
def delete_community_channel(channel_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    channel = db.query(models.CommunityChannel).filter(models.CommunityChannel.id == channel_id).first()
    
    if not channel:
        raise HTTPException(status_code=404, detail="Channel not found")
        
    community = db.query(models.Community).filter(models.Community.id == channel.community_id).first()
    if community.owner_id != user.id:
        raise HTTPException(status_code=403, detail="Only the community owner can delete channels")
        
    db.delete(channel)
    db.commit()
    return {"status": "success", "message": "Channel deleted"}

# ----------------- VideoSDK Calling Endpoints -----------------

@app.get("/api/v1/calls/token")
def get_videosdk_token(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    if not user:
        raise HTTPException(status_code=401, detail="Invalid token")

    api_key = settings.VIDEOSDK_API_KEY
    secret_key = settings.VIDEOSDK_SECRET_KEY

    # Use default dummy keys if not configured
    if api_key == "your_videosdk_api_key_here" or secret_key == "your_videosdk_secret_key_here":
        api_key = "dummy_key"
        secret_key = "dummy_secret"

    import time
    import uuid
    from jose import jwt

    payload = {
        "apikey": api_key,
        "permissions": ["allow_join", "allow_mod"],
        "iat": int(time.time()),
        "exp": int(time.time() + 86400),
        "jti": str(uuid.uuid4()),
        "version": 2
    }
    videosdk_token = jwt.encode(payload, secret_key, algorithm="HS256")
    return {"token": videosdk_token}

@app.post("/api/v1/calls/create-room")
def create_videosdk_room(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    if not user:
        raise HTTPException(status_code=401, detail="Invalid token")

    api_key = settings.VIDEOSDK_API_KEY
    secret_key = settings.VIDEOSDK_SECRET_KEY

    # If dummy keys, return a mock roomId
    if api_key == "your_videosdk_api_key_here" or secret_key == "your_videosdk_secret_key_here":
        import uuid
        return {"roomId": f"mock-{str(uuid.uuid4())[:8]}"}

    # Generate token for API call
    import time
    import uuid
    from jose import jwt
    import urllib.request
    import json

    payload = {
        "apikey": api_key,
        "permissions": ["allow_join", "allow_mod"],
        "iat": int(time.time()),
        "exp": int(time.time() + 3600),
        "jti": str(uuid.uuid4()),
        "version": 2
    }
    api_token = jwt.encode(payload, secret_key, algorithm="HS256")

    try:
        req = urllib.request.Request(
            "https://api.videosdk.live/v2/rooms",
            headers={
                "authorization": api_token,
                "Content-Type": "application/json"
            },
            method="POST"
        )
        with urllib.request.urlopen(req, timeout=10) as response:
            res_data = json.loads(response.read().decode())
            return {"roomId": res_data.get("roomId")}
    except Exception as e:
        # Fallback to mock room ID in case of API failure or lack of internet
        return {"roomId": f"mock-{str(uuid.uuid4())[:8]}", "warning": str(e)}

# ----------------- Metered.ca ICE/TURN Server Endpoint -----------------

@app.get("/api/v1/calls/ice-servers")
def get_ice_servers(token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    if not user:
        raise HTTPException(status_code=401, detail="Invalid token")

    app_name = getattr(settings, "METERED_APP_NAME", "your_metered_app_name_here")
    api_key = getattr(settings, "METERED_API_KEY", "your_metered_api_key_here")

    # If user has configured their own keys, fetch dynamically from their dashboard
    if app_name != "your_metered_app_name_here" and api_key != "your_metered_api_key_here":
        import urllib.request
        import json
        try:
            url = f"https://{app_name}.metered.live/api/v1/turn/credentials?apiKey={api_key}"
            req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(req, timeout=5) as response:
                return json.loads(response.read().decode())
        except Exception as e:
            print(f"Error fetching custom Metered ICE servers: {e}")

    # Fallback/Default: generate credentials dynamically for staticauth.openrelay.metered.ca
    # which is 100% free and requires zero signup or credit cards!
    import hmac
    import hashlib
    import base64
    import time

    secret = "openrelayprojectsecret"
    ttl = 86400  # valid for 24 hours
    timestamp = int(time.time()) + ttl
    turn_username = f"{timestamp}:{user.id}"

    # HMAC-SHA1 signature of the username using openrelayprojectsecret
    hmac_obj = hmac.new(
        secret.encode('utf-8'),
        turn_username.encode('utf-8'),
        hashlib.sha1
    )
    turn_password = base64.b64encode(hmac_obj.digest()).decode('utf-8')

    return [
        {
            "urls": [
                "stun:staticauth.openrelay.metered.ca:80",
                "stun:staticauth.openrelay.metered.ca:443",
                "turn:staticauth.openrelay.metered.ca:80",
                "turn:staticauth.openrelay.metered.ca:443",
                "turn:staticauth.openrelay.metered.ca:443?transport=tcp",
                "turns:staticauth.openrelay.metered.ca:443?transport=tcp"
            ],
            "username": turn_username,
            "credential": turn_password
        }
    ]

# ----------------- WebRTC Voice Room Signaling -----------------

class VoiceRoomManager:
    def __init__(self):
        # channel_id -> user_id -> WebSocket
        self.active_connections: Dict[str, Dict[str, WebSocket]] = {}

    async def connect(self, websocket: WebSocket, channel_id: str, user_id: str):
        await websocket.accept()
        # Normalize user_id to lowercase to match client-side normalization
        user_id = user_id.lower()
        if channel_id not in self.active_connections:
            self.active_connections[channel_id] = {}
        self.active_connections[channel_id][user_id] = websocket
        
        # Notify others in the room that a new user joined
        existing_users = [uid for uid in self.active_connections[channel_id] if uid != user_id]
        
        # Send current users to the new user
        await websocket.send_json({
            "type": "room_users",
            "users": existing_users
        })
        
        # Tell existing users about the new user
        await self.broadcast(channel_id, {
            "type": "user_joined",
            "user_id": user_id
        }, exclude=user_id)

    def disconnect(self, channel_id: str, user_id: str):
        if channel_id in self.active_connections:
            if user_id in self.active_connections[channel_id]:
                del self.active_connections[channel_id][user_id]
            if not self.active_connections[channel_id]:
                del self.active_connections[channel_id]

    async def broadcast(self, channel_id: str, message: dict, exclude: str = None):
        if channel_id in self.active_connections:
            for uid, connection in self.active_connections[channel_id].items():
                if uid != exclude:
                    try:
                        await connection.send_json(message)
                    except Exception:
                        pass

    async def send_personal_message(self, message: dict, channel_id: str, target_user_id: str):
        if channel_id in self.active_connections:
            if target_user_id in self.active_connections[channel_id]:
                try:
                    await self.active_connections[channel_id][target_user_id].send_json(message)
                except Exception:
                    pass

voice_manager = VoiceRoomManager()

@app.websocket("/api/v1/voice/{channel_id}")
async def voice_websocket_endpoint(websocket: WebSocket, channel_id: str, token: str):
    # In a real app, validate token properly. For now, use a mock or extract user_id
    # We will assume token is the user ID for WebRTC testing purposes
    user_id = token.lower()  # Normalize to lowercase
    await voice_manager.connect(websocket, channel_id, user_id)
    try:
        while True:
            data = await websocket.receive_text()
            message = json.loads(data)
            
            # WebRTC Signaling Messages: offer, answer, ice_candidate
            if message.get("type") == "ping":
                await websocket.send_text(json.dumps({"type": "ping", "status": "pong"}))
                continue

            target = message.get("target")
            
            if target:
                # Forward SDP or ICE to specific target (normalize target too)
                message["sender"] = user_id
                await voice_manager.send_personal_message(message, channel_id, target.lower())
            else:
                # Broadcast (e.g. mute status)
                message["sender"] = user_id
                await voice_manager.broadcast(channel_id, message, exclude=user_id)
                
    except WebSocketDisconnect:
        voice_manager.disconnect(channel_id, user_id)
        await voice_manager.broadcast(channel_id, {
            "type": "user_left",
            "user_id": user_id
        })

@app.get("/api/v1/communities/channels/{channel_id}/messages", response_model=List[schemas.CommunityMessageResponse])
def get_channel_messages(channel_id: uuid.UUID, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    
    # Verify member of parent community
    channel = db.query(models.CommunityChannel).filter(models.CommunityChannel.id == channel_id).first()
    if not channel:
        raise HTTPException(status_code=404, detail="Channel not found")
        
    member = db.query(models.CommunityMember).filter(
        models.CommunityMember.community_id == channel.community_id,
        models.CommunityMember.user_id == user.id
    ).first()
    if not member:
        raise HTTPException(status_code=403, detail="Not a member of this community")
        
    # Fetch messages
    msgs = db.query(models.CommunityMessage).filter(
        models.CommunityMessage.channel_id == channel_id
    ).order_by(models.CommunityMessage.created_at.asc()).limit(100).all()
    
    # Populate sender name dynamically
    res = []
    for m in msgs:
        prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == m.sender_id).first()
        sender_name = prof.display_name if prof else "Member"
        
        # Map to schema
        res.append(schemas.CommunityMessageResponse(
            id=m.id,
            community_id=m.community_id,
            channel_id=m.channel_id,
            sender_id=m.sender_id,
            sender_name=sender_name,
            content=m.content,
            message_type=m.message_type,
            created_at=m.created_at
        ))
    return res

@app.post("/api/v1/communities/channels/{channel_id}/messages", response_model=schemas.CommunityMessageResponse)
async def send_channel_message(channel_id: uuid.UUID, data: schemas.CommunityMessageCreate, token: str, db: Session = Depends(get_db)):
    user = get_current_user(token, db)
    
    channel = db.query(models.CommunityChannel).filter(models.CommunityChannel.id == channel_id).first()
    if not channel:
        raise HTTPException(status_code=404, detail="Channel not found")
        
    member = db.query(models.CommunityMember).filter(
        models.CommunityMember.community_id == channel.community_id,
        models.CommunityMember.user_id == user.id
    ).first()
    if not member:
        raise HTTPException(status_code=403, detail="Not a member of this community")
        
    new_msg = models.CommunityMessage(
        community_id=channel.community_id,
        channel_id=channel_id,
        sender_id=user.id,
        content=data.content,
        message_type="text"
    )
    db.add(new_msg)
    db.commit()
    db.refresh(new_msg)
    
    prof = db.query(models.UserProfile).filter(models.UserProfile.user_id == user.id).first()
    sender_name = prof.display_name if prof else "Member"
    
    response_data = schemas.CommunityMessageResponse(
        id=new_msg.id,
        community_id=new_msg.community_id,
        channel_id=new_msg.channel_id,
        sender_id=new_msg.sender_id,
        sender_name=sender_name,
        content=new_msg.content,
        message_type=new_msg.message_type,
        created_at=new_msg.created_at
    )
    
    # WebSocket Broadcast logic
    members = db.query(models.CommunityMember.user_id).filter(
        models.CommunityMember.community_id == channel.community_id
    ).all()
    
    member_ids = {str(m[0]) for m in members}
    
    event_packet = {
        "community_msg_event": "received",
        "message": {
            "id": str(new_msg.id),
            "community_id": str(new_msg.community_id),
            "channel_id": str(new_msg.channel_id),
            "sender_id": str(new_msg.sender_id),
            "sender_name": sender_name,
            "content": new_msg.content,
            "message_type": new_msg.message_type,
            "created_at": new_msg.created_at.isoformat() if new_msg.created_at else datetime.utcnow().isoformat()
        }
    }
    
    for online_user_id, client_ws in list(ws_active_registry.items()):
        if str(online_user_id) in member_ids and str(online_user_id) != str(user.id):
            try:
                await client_ws.send_text(json.dumps(event_packet))
            except Exception as e:
                print(f"Error broadcasting community message to {online_user_id}: {e}")
                
    return response_data
