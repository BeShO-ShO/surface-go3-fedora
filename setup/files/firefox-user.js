// Surface Go 3 iGPU has no AV1 hw decode; force VP9/H.264 for battery life
user_pref("media.av1.enabled", false);
