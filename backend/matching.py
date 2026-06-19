import csv
import os
from typing import Dict, Any, List

# Load CSV on startup
CSV_PATH = os.path.join(os.path.dirname(__file__), "data", "all_nak_pad_boy_girl.csv")
compatibility_db = {}

if os.path.exists(CSV_PATH):
    try:
        with open(CSV_PATH, mode="r", encoding="utf-8") as f:
            reader = csv.reader(f)
            for row in reader:
                if not row or len(row) < 13:
                    continue
                # Key: (boy_star, boy_pad, girl_star, girl_pad)
                key = (int(row[0]), int(row[1]), int(row[2]), int(row[3]))
                compatibility_db[key] = {
                    "varna": float(row[4]),
                    "vashya": float(row[5]),
                    "gana": float(row[6]),
                    "tara": float(row[7]),
                    "yoni": float(row[8]),
                    "graha_maitri": float(row[9]),
                    "bhakoot": float(row[10]),
                    "nadi": float(row[11]),
                    "score": float(row[12])
                }
        print(f"Loaded {len(compatibility_db)} matchmaking permutations successfully.")
    except Exception as e:
        print(f"Error loading matchmaking database: {e}")
else:
    print(f"Matchmaking database not found at: {CSV_PATH}")


def get_match_breakdown(
    gender_a: str,
    nak_a: int,
    pad_a: int,
    gender_b: str,
    nak_b: int,
    pad_b: int,
    match_type: str,
    id_a: str,
    id_b: str
) -> Dict[str, Any]:
    is_life_partner = match_type == "life_partner"
    
    # For Life Partner, role assignment depends strictly on gender.
    if is_life_partner:
        if gender_a and gender_a.lower() == "male":
            boy_nak, boy_pad = nak_a, pad_a
            girl_nak, girl_pad = nak_b, pad_b
        elif gender_b and gender_b.lower() == "male":
            boy_nak, boy_pad = nak_b, pad_b
            girl_nak, girl_pad = nak_a, pad_a
        else:
            # Fallback if both are unspecified or same gender
            boy_nak, boy_pad = nak_a, pad_a
            girl_nak, girl_pad = nak_b, pad_b
    else:
        # Deterministic role assignment based on sorted user IDs to guarantee symmetric results
        if id_a < id_b:
            boy_nak, boy_pad = nak_a, pad_a
            girl_nak, girl_pad = nak_b, pad_b
        else:
            boy_nak, boy_pad = nak_b, pad_b
            girl_nak, girl_pad = nak_a, pad_a

    key = (boy_nak, boy_pad, girl_nak, girl_pad)
    
    if key in compatibility_db:
        data = compatibility_db[key]
    else:
        # Fallback values if database doesn't have the entry
        data = {
            "varna": 1.0,
            "vashya": 2.0,
            "gana": 6.0,
            "tara": 1.5,
            "yoni": 4.0,
            "graha_maitri": 5.0,
            "bhakoot": 7.0,
            "nadi": 8.0,
            "score": 34.5
        }

    # Scale Tara by 2.0 (since the database max is 1.5, and standard Tara max score is 3.0)
    tara_score = data["tara"] * 2.0
    
    breakdown = []
    
    # 1. Work & Ego Vibe (Varna)
    breakdown.append({
        "name": "Work & Ego Vibe",
        "score": data["varna"],
        "max_score": 1.0,
        "goal": "Support life goals instead of clashing egos"
    })
    
    # 2. The Power Dynamics (Vashya)
    breakdown.append({
        "name": "The Power Dynamics",
        "score": data["vashya"],
        "max_score": 2.0,
        "goal": "Balanced relationship without one dominating"
    })
    
    # 3. The Luck & Health Tracker (Tara)
    breakdown.append({
        "name": "The Luck & Health Tracker",
        "score": tara_score,
        "max_score": 3.0,
        "goal": "Bring health, longevity, and positive energy"
    })
    
    # 4. The Physical Chemistry (Yoni) - Life Partner Only
    if is_life_partner:
        breakdown.append({
            "name": "The Physical Chemistry",
            "score": data["yoni"],
            "max_score": 4.0,
            "goal": "Natural and passionate physical chemistry"
        })
        
    # 5. The BFF Connection (Graha Maitri)
    breakdown.append({
        "name": "The BFF Connection",
        "score": data["graha_maitri"],
        "max_score": 5.0,
        "goal": "Talking for hours and emotional connection"
    })
    
    # 6. The Behavior & Temperament Match (Gana)
    breakdown.append({
        "name": "The Behavior & Temperament Match",
        "score": data["gana"],
        "max_score": 6.0,
        "goal": "Align daily behavior and lifestyle choices"
    })
    
    # 7. The Wealth & Family Harmony (Bhakoot)
    breakdown.append({
        "name": "The Wealth & Family Harmony",
        "score": data["bhakoot"],
        "max_score": 7.0,
        "goal": "Financial prosperity and minimal family drama"
    })
    
    # 8. The Health & DNA Match (Nadi) - Life Partner Only
    if is_life_partner:
        breakdown.append({
            "name": "The Health & DNA Match",
            "score": data["nadi"],
            "max_score": 8.0,
            "goal": "Check nervous systems and healthy kids"
        })

    total_points = sum(item["score"] for item in breakdown)
    max_possible = 36.0 if is_life_partner else 24.0
    percentage = round((total_points / max_possible) * 100, 1)
    
    return {
        "score": percentage,
        "total_points": total_points,
        "max_points": max_possible,
        "breakdown": breakdown
    }
