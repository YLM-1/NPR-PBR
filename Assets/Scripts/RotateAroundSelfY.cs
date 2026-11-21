using UnityEngine;

public class RotateAroundSelfY : MonoBehaviour
{
    [Tooltip("每秒旋转角度，负数表示反向")]
    public float rotateSpeed = 90f;

    [Tooltip("脸部材质：每帧写入旋转后的头部朝向；留空则只旋转")]
    public Material faceMaterial;

    private float _baseYaw;
    private Vector3 _baseForward = Vector3.forward;
    private Vector3 _baseRight = Vector3.right;
    private Vector3 _baseUp = Vector3.up;

    private void Start()
    {
        _baseYaw = transform.eulerAngles.y;

        if (faceMaterial != null)
        {
            _baseForward = GetSafe("_HeadForward", Vector3.forward);
            _baseRight = GetSafe("_HeadRight", Vector3.right);
            _baseUp = GetSafe("_HeadUp", Vector3.up);
        }
    }

    private void Update()
    {
        // 绕自身 Y 轴旋转
        transform.Rotate(0f, rotateSpeed * Time.deltaTime, 0f, Space.Self);

        if (faceMaterial == null) return;

        // 把材质原有的头部朝向按旋转增量转一下，写回材质
        float delta = Mathf.DeltaAngle(_baseYaw, transform.eulerAngles.y);
        Quaternion yaw = Quaternion.Euler(0f, delta, 0f);

        faceMaterial.SetVector("_HeadForward", yaw * _baseForward);
        faceMaterial.SetVector("_HeadRight", yaw * _baseRight);
        faceMaterial.SetVector("_HeadUp", _baseUp);
    }

    private void OnDisable()
    {
        // 退出播放时恢复原始朝向，避免材质残留旋转后的值
        if (faceMaterial == null) return;

        faceMaterial.SetVector("_HeadForward", _baseForward);
        faceMaterial.SetVector("_HeadRight", _baseRight);
        faceMaterial.SetVector("_HeadUp", _baseUp);
    }

    private Vector3 GetSafe(string propertyName, Vector3 fallback)
    {
        Vector4 v = faceMaterial.GetVector(propertyName);
        Vector3 r = new Vector3(v.x, v.y, v.z);
        return r.sqrMagnitude < 0.000001f ? fallback : r;
    }
}
