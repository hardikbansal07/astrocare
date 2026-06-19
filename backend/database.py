from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker
from config import settings

# Attempt PostgreSQL connection, fall back to SQLite if offline (helpful for local dev)
try:
    engine = create_engine(settings.DATABASE_URL)
    # Trigger a quick connection test
    with engine.connect() as conn:
        pass
except Exception as e:
    print(f"PostgreSQL connection refused ({e}). Falling back to SQLite for local testing.")
    engine = create_engine("sqlite:///./astrocare.db", connect_args={"check_same_thread": False})

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()

# Dependency to yield database session in endpoints
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
