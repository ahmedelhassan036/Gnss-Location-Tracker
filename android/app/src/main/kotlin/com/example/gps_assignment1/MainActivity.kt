package com.example.gps_assignment1

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.GnssStatus
import android.location.LocationManager
import android.os.Build
import androidx.annotation.NonNull
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity: FlutterActivity() {
    private val GNSS_CHANNEL = "gnss_channel"
    private var locationManager: LocationManager? = null
    private var gnssCallback: GnssStatus.Callback? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, GNSS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    startGnssTracking(events)
                }

                override fun onCancel(arguments: Any?) {
                    stopGnssTracking()
                }
            }
        )
    }

    private fun startGnssTracking(events: EventChannel.EventSink?) {
        locationManager = getSystemService(Context.LOCATION_SERVICE) as LocationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            gnssCallback = object : GnssStatus.Callback() {
                override fun onSatelliteStatusChanged(status: GnssStatus) {
                    val satellites = ArrayList<Map<String, Any>>()
                    for (i in 0 until status.satelliteCount) {
                        val sat = HashMap<String, Any>()
                        sat["svid"] = status.getSvid(i)
                        sat["constellationType"] = status.getConstellationType(i)
                        sat["cn0DbHz"] = status.getCn0DbHz(i)
                        satellites.add(sat)
                    }
                    events?.success(satellites)
                }
            }

            if (ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
                locationManager?.registerGnssStatusCallback(gnssCallback!!, null)
            } else {
                events?.error("PERMISSION_DENIED", "Location permission denied", null)
            }
        } else {
            events?.error("UNSUPPORTED", "GNSS Status requires Android N or higher", null)
        }
    }

    private fun stopGnssTracking() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && gnssCallback != null) {
            locationManager?.unregisterGnssStatusCallback(gnssCallback!!)
        }
    }
}