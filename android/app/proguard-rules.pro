# Keep ONNX Runtime JNI classes/methods looked up natively by libonnxruntime4j_jni.so
-keep class ai.onnxruntime.** { *; }
-keep interface ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**

# Keep flutter_onnxruntime plugin bridge
-keep class com.masicai.flutteronnxruntime.** { *; }
