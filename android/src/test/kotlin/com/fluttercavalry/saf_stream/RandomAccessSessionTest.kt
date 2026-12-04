package com.fluttercavalry.saf_stream

import java.io.File
import java.io.FileInputStream
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

internal class RandomAccessSessionTest {
    @Test
    fun readsAndSeeksWithinDocumentRegion() {
        val file = File.createTempFile("random-access", ".bin")
        try {
            file.writeBytes(byteArrayOf(9, 10, 11, 12, 13, 14))
            val source = RandomAccessSession(FileInputStream(file), 1, 4)
            source.use {
                assertEquals(4, it.length())
                assertEquals(0, it.position())
                assertContentEquals(byteArrayOf(10, 11, 12), it.read(3))
                assertEquals(3, it.position())
                assertContentEquals(byteArrayOf(13), it.read(10))
                assertContentEquals(byteArrayOf(), it.read(1))
                it.seek(1)
                assertContentEquals(byteArrayOf(11, 12), it.read(2))
                assertFailsWith<IllegalArgumentException> { it.seek(5) }
                assertEquals(3, it.position())
            }
            assertFailsWith<IllegalStateException> { source.length() }
        } finally {
            file.delete()
        }
    }

    @Test
    fun rejectsUnknownLength() {
        val file = File.createTempFile("random-access", ".bin")
        try {
            FileInputStream(file).use {
                assertFailsWith<IllegalArgumentException> {
                    RandomAccessSession(it, 0, -1)
                }
            }
        } finally {
            file.delete()
        }
    }

}
