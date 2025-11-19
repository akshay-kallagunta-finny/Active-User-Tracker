WITH bounds AS (
  SELECT 
    (CURRENT_DATE - INTERVAL '1 day')::date AS end_date,
    (CURRENT_DATE - INTERVAL '30 days')::date AS start_date
),
base AS (
  SELECT
    ud.user_id,
    LOWER(ud.platform_type) AS platform,
    TO_TIMESTAMP(ud.last_login_at) AS login_time,
    DATE(TO_TIMESTAMP(ud.last_login_at)) AS login_date
  FROM user_device ud
  JOIN finny_user u ON ud.user_id = u.id
  JOIN bounds b ON TRUE
  WHERE TO_TIMESTAMP(ud.last_login_at) >= b.start_date
    AND TO_TIMESTAMP(ud.last_login_at) <  (b.end_date + INTERVAL '1 day')
	AND u.status = 'ACTIVE'
    AND u.mobile_number NOT IN (
      'Id2zL44Xg7EzkXUgl09jjA==','DuviEuzu6FIrlIOYO9sK/g==','zJCmL6/3v89YPNjGC4U/Ww==',
      'GmnOMpVSM7TEWQZg8t1YIA==','wn7IakrMnyo+MSqtKCMp2Q==','otyt6E2EBtwfLjVB3pMofw==',
      'MAjKu0PF3DQxdTkuDxnZ2w==','xLHMOd4X9PugdYNMT6nDIw==','QkOgudA8imv5rmjqnYUbYQ=='
    )
    AND DATE(TO_TIMESTAMP(u.created_at)) <> DATE(TO_TIMESTAMP(ud.last_login_at))
),
per_user_day_platform AS (
  SELECT
    user_id,
    platform,
    login_date,
    login_time,
    ROW_NUMBER() OVER (
      PARTITION BY user_id, login_date, platform
      ORDER BY login_time DESC
    ) AS rn
  FROM base
),
per_user_day AS (
  SELECT
    user_id,
    login_date,
    MAX(CASE WHEN platform = 'android' THEN 1 ELSE 0 END) AS has_android_day,
    MAX(CASE WHEN platform = 'ios'     THEN 1 ELSE 0 END) AS has_ios_day
  FROM per_user_day_platform
  WHERE rn = 1
  GROUP BY user_id, login_date
),
user_platform_usage AS (
  SELECT
    user_id,
    MAX(CASE WHEN platform = 'android' THEN 1 ELSE 0 END) AS has_android,
    MAX(CASE WHEN platform = 'ios' THEN 1 ELSE 0 END) AS has_ios
  FROM per_user_day_platform
  WHERE rn = 1
  GROUP BY user_id
),
final_users AS (
  SELECT
    up.user_id,
    CASE 
      WHEN up.has_android = 1 AND up.has_ios = 0 THEN 'android_only'
      WHEN up.has_android = 0 AND up.has_ios = 1 THEN 'ios_only'
      WHEN up.has_android = 1 AND up.has_ios = 1 THEN 'both_android_ios'
    END AS user_category
  FROM user_platform_usage up
)
SELECT
  CONCAT(TO_CHAR((CURRENT_DATE - INTERVAL '30 days')::date, 'FMMonth DD, YYYY'),
         '-', 
         TO_CHAR((CURRENT_DATE - INTERVAL '1 day')::date, 'FMMonth DD, YYYY')) AS date_range,
  COUNT(*) AS total_users,
  SUM(CASE WHEN user_category = 'android_only' THEN 1 ELSE 0 END) AS android_count,
  SUM(CASE WHEN user_category = 'ios_only' THEN 1 ELSE 0 END) AS ios_count,
  SUM(CASE WHEN user_category = 'both_android_ios' THEN 1 ELSE 0 END) AS both_android_ios
FROM final_users;