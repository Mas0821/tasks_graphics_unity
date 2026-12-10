using UnityEngine;
using System.Collections.Generic;

public class FocusTracker : MonoBehaviour
{
 [Header("Target")]
    public Transform blocks_parent;

    [Header("Queue Settings")]
    public int max_tracked = 10;
    public float move_threshold = 0.5f;

    // 核心输出：外部相机直接读取这个值
    public Vector3 CurrentFocus { get; private set; } 
    
    private List<Rigidbody> all_blocks = new List<Rigidbody>();
    private Queue<Rigidbody> active_blocks = new Queue<Rigidbody>();

    void Start()
    {
        CollectBlocks();
        if (all_blocks.Count > 0)
        {
            CurrentFocus = all_blocks[0].position; // 初始焦点设为第一个方块
        }
    }

    void Update()
    {
        // 因为只是更新数据，放在 Update 里即可，相机会在 LateUpdate 读取
        UpdateFocusData();
    }

    private void CollectBlocks()
    {
        if (blocks_parent == null) return;
        all_blocks.Clear();
        for (int i = 0; i < blocks_parent.childCount; i++)
        {
            Rigidbody rb = blocks_parent.GetChild(i).GetComponent<Rigidbody>();
            if (rb != null) all_blocks.Add(rb);
        }
    }

    private void UpdateFocusData()
    {
        if (all_blocks.Count == 0)
        {
            CollectBlocks();
            if (all_blocks.Count == 0) return;
        }

        // 1. 扫描活跃方块
        foreach (var rb in all_blocks)
        {
            if (rb.position.x >= 0) continue;

            if (rb.linearVelocity.sqrMagnitude > move_threshold * move_threshold && !active_blocks.Contains(rb))
            {
                active_blocks.Enqueue(rb);
                if (active_blocks.Count > max_tracked)
                {
                    active_blocks.Dequeue();
                }
            }
        }

        // 2. 如果队列为空，保持上一次的焦点位置，不要动（防止镜头突然跳回原点）
        if (active_blocks.Count == 0) return;

        // 3. 计算重心
        Vector3 focus = Vector3.zero;
        foreach (var rb in active_blocks)
        {
            focus += rb.position;
        }
        CurrentFocus = focus / active_blocks.Count;
    }
}
