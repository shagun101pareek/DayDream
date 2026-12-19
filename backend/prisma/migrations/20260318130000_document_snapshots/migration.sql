-- CreateTable
CREATE TABLE "document_snapshots" (
    "id" UUID NOT NULL,
    "notebook_id" UUID NOT NULL,
    "object_key" TEXT NOT NULL,
    "content_revision" INTEGER NOT NULL DEFAULT 1,
    "byte_size" INTEGER NOT NULL,
    "checksum_sha256" TEXT NOT NULL,
    "content_type" TEXT NOT NULL DEFAULT 'application/json',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "document_snapshots_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "document_snapshots_notebook_id_key" ON "document_snapshots"("notebook_id");

-- AddForeignKey
ALTER TABLE "document_snapshots" ADD CONSTRAINT "document_snapshots_notebook_id_fkey" FOREIGN KEY ("notebook_id") REFERENCES "notebooks"("id") ON DELETE CASCADE ON UPDATE CASCADE;
