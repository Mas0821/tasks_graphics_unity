using UnityEngine;
using System.Collections.Generic;
using UnityEngine.InputSystem;

public class CameraDirector : MonoBehaviour
{
    private enum CameraState
    {
        FOLLOW_BALL,
        FOLLOW_BLOCKS
    }

    [Header("Target")]
    public Transform ball;
    // public Transform blocks_parent;     // Spawner
    public FocusTracker focusTracker;   // dynamic data of blocks

    [Header("cam stage I: follow ball")]
    public Vector3 look_offset_ball = new Vector3(0, 1, -2);   // Camera locates at back-above the ball
    public float smooth_time_ball = 0.3f;

    [Header("cam stage II: follow blocks")]
    public float smooth_time_block = 0.5f;
    public float height_block = 1f;                              // hight of camera (while following blocks)
    // public Vector3 look_offset_block = new Vector3(0, 5, -10);

    // public int max_tracked = 10;
    // public float move_threshold = 0.5f; // m/s

    private CameraState current_state = CameraState.FOLLOW_BALL;
    private Vector3 velocity = Vector3.zero;                    // for SmoothDamp

    // private List<Rigidbody> all_blocks = new List<Rigidbody>();
    // private Queue<Rigidbody> active_blocks = new Queue<Rigidbody>();
    // private int currentBlockIndex = 0;

    void Start()
    {
        // int count = 0;

        // if (blocks_parent != null)
        // {
        //     for (int i = 0; i < blocks_parent.childCount; i++)
        //     {
        //         Rigidbody rb = blocks_parent.GetChild(i).GetComponent<Rigidbody>();
        //         if (rb != null) all_blocks.Add(rb);
        //         else Debug.Log("rb == null");
        //         count ++;
        //     }
        // }
        // Debug.Log($"blocksParent has {count} blocks in blockList");

        // status at start
        if (ball != null)
        {
            transform.position = ball.position + look_offset_ball;
            transform.LookAt(ball);
        }
    }

    void LateUpdate()
    {
        if (ball == null) return;

        // for test
        if (Keyboard.current.spaceKey.wasPressedThisFrame) 
        {
            SwitchCamMode();
        }

        switch (current_state)
        {
            case CameraState.FOLLOW_BALL:
                UpdateFollowBall();
                // Debug.Log($"switch to FollowBall");
                break;

            case CameraState.FOLLOW_BLOCKS:
                // UpdateFollowBlocksWithQueue();
                UpdateFollowBlocks();
                // Debug.Log($"switch to FollowBlocks");
                break;
        }
    }

    // private void CollectBlocks()
    // {
    //     if (blocks_parent == null) return;
        
    //     all_blocks.Clear();
    //     for (int i = 0; i < blocks_parent.childCount; i++)
    //     {
    //         Rigidbody rb = blocks_parent.GetChild(i).GetComponent<Rigidbody>();
    //         if (rb != null) all_blocks.Add(rb);
    //     }
    //     Debug.Log($"Dynamic collected {all_blocks.Count} blocks from parent.");
    // }

    private void UpdateFollowBall()
    {
        Vector3 desiredPosition = ball.position + look_offset_ball;
        transform.position = Vector3.SmoothDamp(transform.position, desiredPosition, ref velocity, smooth_time_ball);
        Quaternion targetRotation = Quaternion.LookRotation(ball.position - transform.position);
        transform.rotation = Quaternion.Slerp(transform.rotation, targetRotation, Time.deltaTime * 5f);
    }

    // private void UpdateFollowBlocksWithQueue()
    // {
    //     if (all_blocks.Count == 0)
    //     {
    //         CollectBlocks();
    //         if (all_blocks.Count == 0)
    //         {
    //             Debug.Log("all_blocks.Count == 0");
    //             return;
    //         }
    //     } 

    //     // 1. 扫描所有方块，把新发生运动的方块加入队列
    //     foreach (var rb in all_blocks)
    //     {
    //         if(rb.position.x < 0)   // only follow one side of circle
    //             // 如果速度大于阈值，并且队列里还没有它
    //             if (rb.linearVelocity.sqrMagnitude > move_threshold * move_threshold && !active_blocks.Contains(rb))
    //             {
    //                 active_blocks.Enqueue(rb);
    //                 // Debug.Log($"queue add {rb.position}");
    //                 if (active_blocks.Count > max_tracked)
    //                 {
    //                     active_blocks.Dequeue();
    //                     // Debug.Log("queue dequeue");
    //                 }
    //             }
    //     }

    //     // 2. 如果队列为空，说明还没开始倒，或者全倒完了
    //     if (active_blocks.Count == 0)
    //     {
    //         Debug.Log("active_blocks.Count == 0");
    //         return;
    //     } 

    //     // 3. 计算当前队列中这 N 个方块的“局部重心”
    //     Vector3 focus = Vector3.zero;
    //     foreach (var rb in active_blocks)
    //     {
    //         focus += rb.position;
    //     }
    //     focus /= active_blocks.Count;

    //     // 4. 相机移动逻辑（计算位置和朝向）
    //     Vector3 desired = focus + new Vector3(0, height_block, -5);
    //     transform.position = Vector3.SmoothDamp(transform.position, desired, ref velocity, smooth_time_block);

    //     // 让相机看向这个局部重心
    //     Quaternion target_rotation = Quaternion.LookRotation(focus - transform.position);
    //     transform.rotation = Quaternion.Slerp(transform.rotation, target_rotation, Time.deltaTime * 5f);
    // }

    private void UpdateFollowBlocks()
    {
        if (focusTracker == null) return;

        // 直接从 Tracker 拿数据
        Vector3 focus = focusTracker.CurrentFocus;

        Vector3 desired = focus + new Vector3(0, height_block, -5);
        transform.position = Vector3.SmoothDamp(transform.position, desired, ref velocity, smooth_time_block);

        Quaternion target_rotation = Quaternion.LookRotation(focus - transform.position);
        transform.rotation = Quaternion.Slerp(transform.rotation, target_rotation, Time.deltaTime * 5f);
    }

    public void SwitchCamMode()
    {
        if (current_state == CameraState.FOLLOW_BALL)
        {
            current_state = CameraState.FOLLOW_BLOCKS;
            velocity = Vector3.zero;
            // UpdateFollowBlocksWithQueue();
            Debug.Log("cam switch to FOLLOW_BLOCKS");
        }
        else
        {
            current_state = CameraState.FOLLOW_BALL;
            // UpdateFollowBall();
            Debug.Log("cam switch to FOLLOW_BALL");
        }
    }

    public void StartFollowingBlocks()
    {
        if (current_state == CameraState.FOLLOW_BALL)
        {
            current_state = CameraState.FOLLOW_BLOCKS;
            velocity = Vector3.zero;    // reset, prevent inertia causing
            // active_blocks.Clear();   // 切换时清空队列
            Debug.Log("do StartFollowingBlocks()");
        }
    }
}