package com.fluttercavalry.saf_stream

import java.io.Closeable
import java.io.FileInputStream
import java.nio.ByteBuffer

internal class RandomAccessSession(
    private val input: FileInputStream,
    private val start: Long,
    private val size: Long,
) : Closeable {
    private val channel = input.channel

    init {
        require(start >= 0 && size >= 0 && start <= Long.MAX_VALUE - size) {
            "Random access requires a known document length"
        }
        channel.position(start + size)
        check(channel.position() == start + size) { "Document descriptor is not seekable" }
        channel.position(start)
        check(channel.position() == start) { "Document descriptor is not seekable" }
    }

    @Synchronized
    fun length(): Long {
        check(channel.isOpen) { "Random access source is closed" }
        return size
    }

    @Synchronized
    fun position(): Long = channel.position() - start

    @Synchronized
    fun seek(position: Long) {
        require(position in 0..size) { "Position is outside the document" }
        channel.position(start + position)
        check(channel.position() == start + position) { "Failed to seek document" }
    }

    @Synchronized
    fun read(count: Int): ByteArray {
        require(count >= 0) { "Count must be non-negative" }
        val remaining = (size - position()).coerceAtLeast(0)
        val bytes = ByteArray(minOf(count.toLong(), remaining).toInt())
        val buffer = ByteBuffer.wrap(bytes)
        while (buffer.hasRemaining()) {
            val n = channel.read(buffer)
            if (n <= 0) break
        }
        return if (buffer.position() == bytes.size) bytes else bytes.copyOf(buffer.position())
    }

    @Synchronized
    override fun close() {
        input.close()
    }
}
