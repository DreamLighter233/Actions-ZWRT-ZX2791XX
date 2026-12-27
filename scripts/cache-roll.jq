# cache-roll.jq —— 从 gh cache list 的 JSON 里挑出该删的旧代，输出 "<id>\t<key>"
#   用法：gh cache list --json id,key,createdAt > all.json && jq -r -f scripts/cache-roll.jq all.json
#   构建缓存按前缀分组（剥 -early / 40 位工具链指纹 / 6 位周号），每组只保留最新正式 key（没有正式版才留 -early）；
#   ccache 滚动缓存（zwrt-ccache-*）剥掉尾部 -<run_id>-<attempt> 分组，每组只保留创建时间最新的一份；
#   dl 缓存只保留最新一周（旧周是它的子集）。
[ .[]
  | select(.key | startswith("zwrt-"))
]
| group_by(.key
    | if startswith("zwrt-ccache-") then
        sub("-[0-9]+-[0-9]+$"; "")
      else
        (sub("-early$"; "") | sub("-[0-9a-f]{40}$"; "") | sub("-[0-9]{6}$"; ""))
      end)
| map(
    (sort_by(.createdAt) | reverse) as $g
    | ($g | map(select(.key | endswith("-early") | not)) | first) as $keep
    | if $keep then ($g | map(select(.key != $keep.key)))
      else ($g | .[1:])
      end
  )
| flatten
| .[] | [.id, .key] | @tsv
