using UnityEngine;
using System.Collections.Generic;
using UnityEngine.InputSystem;

public class CameraDirector : MonoBehaviour
{
    public enum CameraDirState
    {
        FOLLOW_BALL = 0,
        FOLLOW_BLOCKS = 1
    }

    [Header("Target")]
    public Transform ball;
    public FocusTracker focusTracker;           // dynamic data of blocks

    [Header("cam stage I: follow ball")]
    public Vector3 look_offset_ball = new Vector3(0, 1, -2); // Camera locates at back-above the ball
    public float smooth_time_ball = 0.3f;

    [Header("cam stage II: follow blocks")]
    public float smooth_time_block = 0.5f;
    public float height_block = 1f;             // hight of camera (while following blocks)
    
    private CameraDirState current_state = CameraDirState.FOLLOW_BALL;
    private Vector3 velocity = Vector3.zero;    // for SmoothDamp

    void Start()
    {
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
            Debug.Log("Switch CamMode from Keyboard control");
            CameraDirState state = CameraDirState.FOLLOW_BALL;
            if(current_state == CameraDirState.FOLLOW_BALL) state = CameraDirState.FOLLOW_BLOCKS;
            SwitchCamMode(state);
        }

        switch (current_state)
        {
            case CameraDirState.FOLLOW_BALL:
                UpdateFollowBall();
                // Debug.Log("CamMode: FollowBall");
                break;

            case CameraDirState.FOLLOW_BLOCKS:
                UpdateFollowBlocks();
                // Debug.Log("CamMode: FollowBlocks");
                break;
        }
    }

    private void UpdateFollowBall()
    {
        Vector3 desiredPosition = ball.position + look_offset_ball;
        transform.position = Vector3.SmoothDamp(transform.position, desiredPosition, ref velocity, smooth_time_ball);
        Quaternion targetRotation = Quaternion.LookRotation(ball.position - transform.position);
        transform.rotation = Quaternion.Slerp(transform.rotation, targetRotation, Time.deltaTime * 5f);
    }

    private void UpdateFollowBlocks()
    {
        if (focusTracker == null) return;

        // data from tracker
        Vector3 focus = focusTracker.CurrentFocus;

        Vector3 desired = focus + new Vector3(0, height_block, -5);
        transform.position = Vector3.SmoothDamp(transform.position, desired, ref velocity, smooth_time_block);

        Quaternion target_rotation = Quaternion.LookRotation(focus - transform.position);
        transform.rotation = Quaternion.Slerp(transform.rotation, target_rotation, Time.deltaTime * 5f);
    }

    public void SwitchCamMode(CameraDirState state)
    {
        if(state == current_state)
        {
            Debug.Log("already in target state(CamMode)");
            return;
        } 
        if (state == CameraDirState.FOLLOW_BLOCKS)
        {
            current_state = CameraDirState.FOLLOW_BLOCKS;
            velocity = Vector3.zero;
            UpdateFollowBlocks();
            Debug.Log("cam switch to FOLLOW_BLOCKS");
        }
        else
        {
            current_state = CameraDirState.FOLLOW_BALL;
            UpdateFollowBall();
            Debug.Log("cam switch to FOLLOW_BALL");
        }
    }
}