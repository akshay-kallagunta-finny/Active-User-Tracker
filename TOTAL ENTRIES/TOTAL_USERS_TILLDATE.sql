WITH bounds AS (
  SELECT 
    CURRENT_DATE::date AS end_date,
    '2025-08-16'::date AS start_date
),
base AS (
  SELECT
    ud.user_id,
    u.mobile_number,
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
    mobile_number,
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
  SELECT user_id, platform, login_time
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
    b.mobile_number,
    lp.login_time AS last_login_time,
    f.has_both_same_day,
    lp.platform AS latest_platform,
    CASE 
      WHEN f.has_both_same_day = 1 THEN 'both_android_ios'
      WHEN lp.platform = 'android' THEN 'android_only'
      WHEN lp.platform = 'ios' THEN 'ios_only'
    END AS user_category
  FROM flags f
  JOIN latest_platform lp ON lp.user_id = f.user_id
  JOIN base b ON b.user_id = f.user_id AND b.platform = lp.platform AND b.login_time = lp.login_time
)
SELECT
  user_id,
  mobile_number,
  last_login_time,
  user_category
FROM final_users
ORDER BY last_login_time DESC;