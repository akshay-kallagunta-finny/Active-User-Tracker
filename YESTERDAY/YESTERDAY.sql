WITH bounds AS (
  SELECT 
    (CURRENT_DATE - INTERVAL '1 day')::date AS end_date,              -- yesterday
    (CURRENT_DATE - INTERVAL '1 day')::date AS start_date             -- yesterday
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
flags AS (
  SELECT
    d.user_id,
    MAX(CASE WHEN d.has_android_day = 1 AND d.has_ios_day = 1 THEN 1 ELSE 0 END) AS has_both_same_day
  FROM per_user_day d
  GROUP BY d.user_id
),
latest_platform AS (
  SELECT user_id, platform
  FROM (
    SELECT
      user_id,
      platform,
      login_time,
      ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_time DESC) AS rn
    FROM (
      SELECT user_id, platform, login_time
      FROM per_user_day_platform
      WHERE rn = 1
    ) x
  ) y
  WHERE rn = 1
),
final_users AS (
  SELECT
    f.user_id,
    f.has_both_same_day,
    lp.platform AS latest_platform
  FROM flags f
  JOIN latest_platform lp ON lp.user_id = f.user_id
)
SELECT
  TO_CHAR((CURRENT_DATE - INTERVAL '1 day')::date, 'FMMonth DD, YYYY') AS date,
  COUNT(*) AS total_users,
  SUM(CASE WHEN has_both_same_day = 0 AND latest_platform = 'android' THEN 1 ELSE 0 END) AS android_count,
  SUM(CASE WHEN has_both_same_day = 0 AND latest_platform = 'ios'     THEN 1 ELSE 0 END) AS ios_count,
  SUM(CASE WHEN has_both_same_day = 1 THEN 1 ELSE 0 END) AS both_android_ios
FROM final_users;