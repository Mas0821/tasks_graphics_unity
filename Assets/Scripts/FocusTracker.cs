using UnityEngine;
using System.Collections.Generic;

public class FocusTracker : MonoBehaviour
{
 [Header("Target")]
    public Transform blocks_parent;

    [Header("Queue Settings")]
    public int max_tracked = 10;
    public float move_threshold = 0.5f;

    // for output
    public Vector3 CurrentFocus { get; private set; } 
    
    private List<Rigidbody> all_blocks = new List<Rigidbody>();
    private Queue<Rigidbody> active_blocks = new Queue<Rigidbody>();

    void Start()
    {
        CollectBlocks();
        if (all_blocks.Count > 0)
        {
            CurrentFocus = all_blocks[0].position; // init at the first block
        }
    }

    void Update()
    {
        UpdateFocusData();
        // Cam will get data in LateUpdate()
    }

    private void CollectBlocks()
    {
        int count = 0;
        if (blocks_parent == null) return;
        all_blocks.Clear();
        for (int i = 0; i < blocks_parent.childCount; i++)
        {
            Rigidbody rb = blocks_parent.GetChild(i).GetComponent<Rigidbody>();
            if (rb != null) all_blocks.Add(rb);
            count ++;
        }
        Debug.Log($"blocksParent has {count} blocks in blockList");
    }

    private void UpdateFocusData()
    {
        if (all_blocks.Count == 0)
        {
            CollectBlocks();
            if (all_blocks.Count == 0) return;
        }

        // detect the most active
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

        if (active_blocks.Count == 0) return;

        // Calculate new focus
        Vector3 focus = Vector3.zero;
        foreach (var rb in active_blocks)
        {
            focus += rb.position;
        }
        CurrentFocus = focus / active_blocks.Count;
    }
}
