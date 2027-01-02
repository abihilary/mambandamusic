# The ticket scanner (ML Kit) finds its parts by name and calls their empty
# constructors. The release build would strip those, and the camera never starts.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
