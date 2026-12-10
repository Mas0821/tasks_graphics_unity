using UnityEngine;

public class CameraFixed : MonoBehaviour
{
    [Header("Target LookAt")]
    public FocusTracker focusTracker;

    [Header("Smooth")]
    public float smoothSpeed = 5f;

    void LateUpdate()
    {
        if (focusTracker == null) return;
        // fixed camera
        Vector3 targetPoint = focusTracker.CurrentFocus;
        Quaternion targetRotation = Quaternion.LookRotation(targetPoint - transform.position);
        
        // transform.LookAt(targetPoint);   // with .Slerp can move more smoothly
        transform.rotation = Quaternion.Slerp(transform.rotation, targetRotation, Time.deltaTime * smoothSpeed);
    }   
}
