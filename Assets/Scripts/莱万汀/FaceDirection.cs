using System.Collections;
using System.Collections.Generic;
using UnityEngine;

[ExecuteInEditMode]
public class FaceDirection : MonoBehaviour
{
    public Transform HeadPosition;
    public Transform FaceForward;
    public Transform FaceRight;
    public Transform FaceUp;
    public Transform FaceOS;

    void Update()
    {
        if (HeadPosition == null)
        {
            Debug.LogWarning("[FaceDirection] HeadPosition is null!");
            return;
        }
        if (FaceForward == null)
        {
            Debug.LogWarning("[FaceDirection] FaceForward is null!");
            return;
        }
        if (FaceRight == null)
        {
            Debug.LogWarning("[FaceDirection] FaceRight is null!");
            return;
        }
        if (FaceUp == null)
        {
            Debug.LogWarning("[FaceDirection] FaceUp is null!");
            return;
        }

        Vector3 headForward = Vector3.Normalize(FaceForward.position - HeadPosition.position);
        Vector3 headRight = Vector3.Normalize(FaceRight.position - HeadPosition.position);
        Vector3 headUp = Vector3.Normalize(FaceUp.position - HeadPosition.position);
        Vector3 headPosition = HeadPosition.position;

        // 调试输出
        //Debug.Log($"[FaceDirection] HeadPosition: {headPosition}");

        // 设置为全局变量，供所有需要的 Shader 使用，保持原参数名不变
        Shader.SetGlobalVector("_FaceForward", headForward);
        Shader.SetGlobalVector("_FaceRight", headRight);
        Shader.SetGlobalVector("_FaceUp", headUp);
        Shader.SetGlobalVector("_HeadPosition", headPosition);
        if (FaceOS != null)
        {
            Shader.SetGlobalVector("_FacePositionOS", FaceOS.forward);
        }
    }
}
