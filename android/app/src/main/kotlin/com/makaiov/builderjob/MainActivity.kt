package com.makaiov.builderjob

import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(engine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(engine)
        io.flutter.plugin.common.MethodChannel(engine.dartExecutor.binaryMessenger,"stroyka/document")
          .setMethodCallHandler { call, result ->
            if(call.method!="preview" && call.method!="share"){result.notImplemented();return@setMethodCallHandler}
            val bytes=call.argument<ByteArray>("bytes")
            val name=call.argument<String>("name")
            val mime=call.argument<String>("mime")
            if(bytes==null || name==null || mime==null || name.contains("/") || name.startsWith(".")){
                result.error("invalid","Invalid document",null);return@setMethodCallHandler
            }
            Thread {
                try {
                    val dir=java.io.File(cacheDir,"preview/"+java.util.UUID.randomUUID())
                    check(dir.mkdirs())
                    val file=java.io.File(dir,name)
                    file.writeBytes(bytes)
                    val uri=androidx.core.content.FileProvider.getUriForFile(this,packageName+".preview",file)
                    runOnUiThread {
                        try {
                            if (call.method=="share") {
                              val send=android.content.Intent(android.content.Intent.ACTION_SEND)
                                .setType(mime).putExtra(android.content.Intent.EXTRA_STREAM,uri)
                                .addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                              send.clipData=android.content.ClipData.newRawUri(name,uri)
                              startActivity(android.content.Intent.createChooser(send,null))
                            } else startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW)
                                .setDataAndType(uri,mime).addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION))
                            result.success(null)
                        }catch(e:Exception){result.error("viewer","Viewer unavailable",null)}
                    }
                    android.os.Handler(mainLooper).postDelayed({dir.deleteRecursively()},3600000L)
                }catch(e:Exception){runOnUiThread {result.error("document","Unavailable",null)}}
            }.start()
          }
    }
}
